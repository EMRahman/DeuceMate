#!/usr/bin/env node
/*
 * Browser QA for the demo embedded in the home page (docs/website/index.html).
 *   PLAYWRIGHT_MODULE=/path/to/playwright node scripts/qa/home-demo-qa.cjs
 * PLAYWRIGHT_BROWSER=webkit runs it on the Safari engine. No project dependency
 * is added. It serves the site itself: the page reads try.html over HTTP.
 */
"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");

const playwright = require(process.env.PLAYWRIGHT_MODULE || "playwright");
const browserType = playwright[process.env.PLAYWRIGHT_BROWSER || "chromium"];
const ROOT = path.resolve(__dirname, "../../docs/website");
const TYPES = { ".html": "text/html", ".css": "text/css", ".js": "text/javascript", ".png": "image/png", ".jpg": "image/jpeg", ".svg": "image/svg+xml" };
const DEMO_ASSET = /assets\/(watch-demo|watch-app|phone-demo)/;

function serve() {
  const server = http.createServer((req, res) => {
    const file = path.join(ROOT, decodeURIComponent(req.url.split("?")[0]));
    if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { "Content-Type": TYPES[path.extname(file)] || "application/octet-stream" });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise(resolve => server.listen(0, "127.0.0.1", () => resolve(server)));
}

/* Every element's size and key styles outside the Try section. Class names are
   left out because the nav and scroll reveals change theirs as the page moves. */
const layoutSnapshot = () => [...document.querySelectorAll("header.nav, header.nav *, main > section:not(#try), main > section:not(#try) *, footer.footer, footer.footer *")].map(node => {
  const style = getComputedStyle(node);
  return [node.tagName, node.offsetWidth, node.offsetHeight, style.fontSize, style.color, style.padding, style.margin, style.display, style.position].join("|");
});

async function start(browser, options = {}) {
  const context = await browser.newContext({ reducedMotion: "reduce", viewport: { width: 1280, height: 900 }, ...options });
  const page = await context.newPage();
  const errors = [], demoRequests = [];
  // WebKit reports this harmless layout notice as a page error.
  page.on("pageerror", error => { if (!/^ResizeObserver loop/.test(error.message)) errors.push(error.message); });
  page.on("request", request => { if (DEMO_ASSET.test(request.url())) demoRequests.push(request.url()); });
  return { context, page, errors, demoRequests };
}

const score = page => page.evaluate(() => document.querySelector("#watch-demo").__deuceMateDebug.state().currentPointsMe);

async function checkClubFormats(browser, url) {
  const { context, page, errors } = await start(browser, { viewport: { width: 360, height: 800 }, hasTouch: true });
  const screen = page.locator("[data-screen]");
  const games = side => page.locator(`[data-${side}-cells] .w-cell`).textContent();
  const points = side => page.locator(`[data-${side}-pts]`).textContent();
  const next = () => page.locator("#club-next").textContent();
  const click = name => page.getByRole("button", { name, exact: true }).click();
  const win = page.locator("[data-pt-me]");
  const lose = page.locator("[data-pt-opp]");
  const undo = page.locator("[data-undo]");
  const changeover = page.getByRole("dialog", { name: "Changeover" });
  const acknowledge = () => changeover.getByRole("button", { name: "OK", exact: true }).click();
  const clubUrl = new URL("doubles-tournaments-formats.html", url).href;
  try {
    await page.goto(url);
    assert.equal(await page.locator('a[href*="doubles-tournaments-formats"]').count(), 0, "homepage keeps the tournament page unlisted");
    await page.goto(clubUrl);
    await screen.waitFor();
    assert.equal(await page.locator('meta[name="robots"]').getAttribute("content"), "noindex");
    assert.equal(await page.getByRole("button", { name: "Doubles", exact: true }).getAttribute("aria-pressed"), "true");
    assert.equal(await points("me"), "40");
    assert.equal(await points("opp"), "40");
    assert.match(await next(), /receiver chooses the side/i);
    assert.match(await screen.locator("[data-reminder]").textContent(), /Receiver chooses side/);
    assert.ok(await screen.locator(".app-clock").isVisible(), "watch clock is visible");
    assert.match(await screen.locator(".app-clock").textContent(), /^\d{1,2}:\d{2}$/);
    assert.ok(await screen.locator("[data-hr-val]").isVisible(), "heart rate badge is visible");
    assert.match(await screen.locator("[data-hr-val]").textContent(), /^\d{2,3}$/);
    assert.ok(await screen.locator("[data-foot]").isVisible(), "calories and elapsed footer is visible");
    assert.match(await screen.locator("[data-foot]").textContent(), /🔥 \d+ kcal · 🕐 \d+ m \d+ s/);
    assert.ok(await undo.isDisabled(), "scenario's starting score can't be undone");

    await screen.scrollIntoViewIfNeeded();
    const box = await screen.boundingBox();
    await page.mouse.move(box.x + box.width / 2, box.y + box.height * .7);
    await page.mouse.down();
    await page.mouse.move(box.x + box.width / 2, box.y + box.height * .4, { steps: 6 });
    await page.mouse.up();
    assert.equal(await games("me"), "1", "an upward swipe wins the no-ad game");
    await acknowledge();
    await undo.click();
    assert.equal(await points("me"), "40");
    assert.ok(await undo.isDisabled());

    await click("4–4 in tiebreak");
    await lose.tap();
    assert.equal(await games("opp"), "4", "FAST4 finishes on the point after 4–4");
    assert.match(await next(), /Match complete/);
    assert.ok(await win.isDisabled());
    await click("Replay scenario");
    assert.equal(await points("opp"), "4");

    await click("Short Sets");
    await click("6–5 match point");
    await lose.click();
    await acknowledge();
    await win.click();
    await acknowledge();
    assert.equal(await points("me"), "7");
    assert.equal(await points("opp"), "6");
    assert.ok(await win.isEnabled(), "7–6 needs one more point");
    await win.click();
    assert.equal(await games("me"), "5");
    assert.match(await next(), /Match complete/);

    await click("Perpetual Tiebreak");
    await click("1–0 serve rotation");
    assert.match(await next(), /Opponent 1 serves from the ad/);
    assert.equal(await screen.locator("[data-opp-server] .w-doubles-name").textContent(), "S1");
    await win.click();
    assert.match(await next(), /Opponent 1 serves from the deuce/);
    await win.click();
    await acknowledge();
    assert.match(await next(), /Your partner serves from the ad/);
    assert.equal(await screen.locator("[data-me-server] .w-doubles-name").textContent(), "Partner");
    await click("3–2 change ends next");
    await win.click();
    assert.match(await changeover.locator("[data-changeover-reason]").textContent(), /players & balls change ends/, "4–2 is also six total points");
    assert.ok(await win.isDisabled(), "changeovers pause scoring");
    await acknowledge();
    assert.equal(await games("me"), "4");
    await click("Reset scenario");
    assert.equal(await games("me"), "3");
    assert.ok(await changeover.isHidden());
    await click("10–10 plays on");
    await win.click();
    await acknowledge();
    await win.click();
    assert.equal(await games("me"), "12");
    assert.ok(await lose.isEnabled(), "perpetual play continues past a two-point lead after ten");
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), "practice page fits a mobile viewport");
    assert.match(await page.getByRole("link", { name: "Download on the App Store", exact: true }).getAttribute("href"), /id6757105622/);

    for (const [path, format] of [["fast4", "fast4"], ["shortset", "shortSets"], ["perpetual", "perpetualSuperTiebreak"], ["tiebreak", "perpetualSuperTiebreak"]]) {
      await page.goto(new URL(`${path}.html?scene=tiebreak`, url).href);
      await page.waitForURL(destination => destination.pathname.endsWith("/doubles-tournaments-formats.html") && destination.searchParams.get("format") === format);
      assert.equal(await page.getByRole("button", { name: "Doubles", exact: true }).getAttribute("aria-pressed"), "true");
      assert.equal(await page.locator('[data-scene="tiebreak"]').getAttribute("aria-pressed"), "true");
    }
    await page.goto(new URL("fast4.html?type=singles", url).href);
    await page.waitForURL("**/doubles-tournaments-formats.html?*");
    assert.equal(await page.getByRole("button", { name: "Singles", exact: true }).getAttribute("aria-pressed"), "true");

    await page.goto(new URL("try.html?fast4&scene=decider", url).href);
    assert.equal(await page.locator('a[href*="doubles-tournaments-formats"]').count(), 0, "public Watch demo keeps the tournament page unlisted");
    const watchScore = await page.evaluate(() => {
      const state = window.DeuceMateShell.api.stateRef();
      return [state.format, state.matchType, state.sets[0].tieBreakPointsMe, state.sets[0].tieBreakPointsOpponent];
    });
    assert.deepEqual(watchScore, ["fast4", "doubles", 4, 4], "existing Watch deep links keep their presets");
    assert.deepEqual(errors, []);
  } finally { await context.close(); }
}

async function checkMobileQr(browser, url) {
  const { context, page, errors } = await start(browser, { viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true });
  try {
    for (const file of ["index.html", "try.html", "setup.html", "support.html"]) {
      await page.goto(new URL(file, url).href, { waitUntil: "networkidle" });
      const toggle = page.getByRole("button", { name: "Toggle menu" });
      const trigger = page.locator("[data-qr-open]");
      assert.equal(await trigger.isVisible(), false, `${file}: QR link stays inside closed mobile menu`);

      await toggle.tap();
      assert.equal(await toggle.getAttribute("aria-expanded"), "true");
      assert.ok(await trigger.isVisible(), `${file}: Show QR code is visible when mobile menu opens`);

      await trigger.tap();
      assert.equal(await toggle.getAttribute("aria-expanded"), "false", `${file}: mobile menu closes when QR modal opens`);
      const dialog = page.getByRole("dialog", { name: "Share DeuceMate" });
      await dialog.waitFor({ state: "visible" });
      const img = dialog.locator("img.qr-img");
      const naturalWidth = await img.evaluate(node => new Promise((resolve, reject) => {
        if (node.complete) { resolve(node.naturalWidth); return; }
        node.addEventListener("load", () => resolve(node.naturalWidth), { once: true });
        node.addEventListener("error", () => reject(new Error("QR image failed to load")), { once: true });
      }));
      assert.ok(naturalWidth > 0, `${file}: QR SVG renders cleanly`);
      const fits = await dialog.locator(".qr-card").evaluate(card => {
        const rect = card.getBoundingClientRect();
        return rect.left >= 0 && rect.top >= 0 && rect.right <= window.innerWidth && rect.bottom <= window.innerHeight;
      });
      assert.ok(fits, `${file}: QR modal fits within mobile viewport`);
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), `${file}: no horizontal scroll with QR modal open`);

      if (file === "index.html") {
        await page.keyboard.press("Escape");
      } else if (file === "try.html") {
        await dialog.getByRole("button", { name: "Close QR code" }).tap();
      } else {
        await dialog.getByRole("button", { name: "Done" }).tap();
      }
      await dialog.waitFor({ state: "hidden" });
      assert.ok(await toggle.evaluate(node => document.activeElement === node), `${file}: focus returns to menu toggle after closing QR modal`);
    }

    // Live match on try.html: QR modal must isolate keyboard shortcuts (score/undo/stats).
    await page.goto(new URL("try.html?fast4&scene=start", url).href, { waitUntil: "networkidle" });
    const matchSnapshot = () => page.evaluate(() => {
      const s = window.DeuceMateShell.api.stateRef();
      const statsEl = document.querySelector("#watch-demo [data-stats]");
      return [s.currentPointsMe, s.currentPointsOpponent, s.sets[0].gamesMe, s.sets[0].gamesOpponent, statsEl ? statsEl.hidden : true];
    });
    await page.keyboard.press("ArrowUp");
    const beforeModal = await matchSnapshot();
    assert.equal(beforeModal[0], 1, "try.html: baseline point scored so undo/score shortcuts are active");
    await page.getByRole("button", { name: "Toggle menu" }).tap();
    await page.locator("[data-qr-open]").tap();
    const liveQr = page.getByRole("dialog", { name: "Share DeuceMate" });
    await liveQr.waitFor({ state: "visible" });
    for (const key of ["ArrowUp", "ArrowDown", "Backspace", "u", "s", "2"]) {
      await page.keyboard.press(key);
    }
    assert.deepEqual(await matchSnapshot(), beforeModal, "try.html: keyboard shortcuts do not change live match behind QR modal");

    // Clipboard fallback inside native modal dialog must select and copy without inert failure.
    await page.evaluate(() => {
      window.__qrCopied = { text: "", insideDialog: false };
      Object.defineProperty(navigator, "clipboard", {
        configurable: true,
        value: { writeText: () => Promise.reject(new Error("denied")) },
      });
      document.execCommand = cmd => {
        if (cmd !== "copy") return false;
        const active = document.activeElement;
        window.__qrCopied = {
          text: active && active.tagName === "TEXTAREA" ? active.value.slice(active.selectionStart, active.selectionEnd) : "",
          insideDialog: !!(active && active.closest("dialog.qr-overlay")),
        };
        return window.__qrCopied.text.length > 0 && window.__qrCopied.insideDialog;
      };
    });
    await liveQr.getByRole("button", { name: "Copy link" }).tap();
    await liveQr.getByRole("button", { name: "Copied!" }).waitFor({ state: "visible", timeout: 2000 });
    const fallbackResult = await page.evaluate(() => window.__qrCopied);
    assert.deepEqual(fallbackResult, { text: "https://emrahman.github.io/DeuceMate/", insideDialog: true }, "clipboard fallback mounts textarea inside active QR dialog and selects URL");
    assert.ok(await liveQr.getByRole("button", { name: "Copied!" }).evaluate(node => document.activeElement === node), "focus stays on Copy link button after fallback copy");

    await page.keyboard.press("Escape");
    await liveQr.waitFor({ state: "hidden" });

    // Landscape phone viewport: QR modal still fits without clipping horizontally.
    await page.setViewportSize({ width: 667, height: 375 });
    await page.goto(url, { waitUntil: "networkidle" });
    await page.getByRole("button", { name: "Toggle menu" }).tap();
    await page.locator("[data-qr-open]").tap();
    const dialog = page.getByRole("dialog", { name: "Share DeuceMate" });
    await dialog.waitFor({ state: "visible" });
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), "landscape phone has no horizontal scroll with QR modal");
    // Backdrop click dismisses.
    await page.mouse.click(5, 5);
    await dialog.waitFor({ state: "hidden" });
    assert.deepEqual(errors, [], "no page errors during mobile QR checks");
  } finally { await context.close(); }
}

async function run() {
  const server = await serve();
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  const browser = await browserType.launch();
  try {
    {
      const { context, page, errors, demoRequests } = await start(browser);
      await page.goto(url, { waitUntil: "networkidle" });
      assert.equal(demoRequests.length, 0, "the demo must not download until asked for");
      assert.equal(await page.locator(".hero-actions a[href='#try']").count(), 1, "hero button goes to the Try section");
      assert.equal(await page.locator("#nav-links a[href='#try']").count(), 1, "nav goes to the Try section");
      assert.equal(await page.locator("[data-qr-open]").isVisible(), false, "desktop nav keeps the mobile QR item hidden");
      assert.deepEqual(await page.locator("[data-home-try]").evaluateAll(links => links.map(l => l.getAttribute("href"))), ["try.html", "try.html"], "without JS the links open try.html");

      // A lazy image can settle at a slightly different height once it arrives,
      // which would otherwise read as the demo's styles moving the page.
      await page.evaluate(() => Promise.all([...document.images].map(image => { image.loading = "eager"; return image.decode().catch(() => {}); })));
      const before = await page.evaluate(layoutSnapshot);
      await page.getByRole("link", { name: "See sample coaching" }).click();
      const title = page.locator("#iphone-demo .pr-native-section-title", { hasText: "Coaching Insights" });
      await title.waitFor({ state: "visible", timeout: 15000 });
      assert.ok(await page.locator("#iphone-demo .pr-coach-line").count() > 0, "the sample match shows insights");
      assert.equal(await page.locator("[data-home-try-launch]").isVisible(), false, "the launch card gives way to the demo");

      const inFrame = await title.evaluate(node => {
        const box = node.getBoundingClientRect(), frame = node.closest(".phone-body").getBoundingClientRect();
        return box.top >= frame.top && box.bottom <= frame.bottom;
      });
      assert.ok(inFrame, "the insights are scrolled into view inside the phone");
      const panelTop = await page.locator("#panel-iphone").evaluate(node => node.getBoundingClientRect().top);
      assert.ok(panelTop >= 0 && panelTop < 200, `the page lands on the iPhone (top ${panelTop})`);
      assert.ok(await page.locator("#try .about-demo").isVisible(), "the replica disclosure comes with the demo");

      const after = await page.evaluate(layoutSnapshot);
      const changed = before.map((row, i) => row === after[i] ? null : `${row}  =>  ${after[i]}`).filter(Boolean);
      assert.deepEqual(changed.slice(0, 10), [], "the demo's styles must not change the rest of the page");
      assert.deepEqual(errors, [], "no page errors");
      await context.close();
    }

    {
      const { context, page, errors } = await start(browser);
      await page.goto(url, { waitUntil: "networkidle" });
      await page.getByRole("link", { name: "Score on the Watch" }).click();
      // The Watch draws before the iPhone's scripts finish, so wait for the load itself.
      await page.locator("[data-home-try-launch]").waitFor({ state: "hidden", timeout: 15000 });
      const watchTop = await page.locator("#panel-watch").evaluate(node => node.getBoundingClientRect().top);
      assert.ok(watchTop >= 0 && watchTop < 200, `the page lands on the Watch (top ${watchTop})`);

      const watch = page.locator("#watch-demo");
      await watch.getByRole("button", { name: /Start Match/ }).first().click();
      await watch.getByRole("button", { name: "Warm Up Complete", exact: true }).first().click();
      await watch.getByRole("button", { name: "Me", exact: true }).first().click();
      await watch.locator("[data-me-row]").waitFor({ state: "visible" });
      const scoreBefore = await score(page);
      await page.keyboard.press("ArrowUp");
      assert.notEqual(await score(page), scoreBefore, "arrow keys score once the Watch is in use");

      await page.locator("footer").scrollIntoViewIfNeeded();
      await page.waitForTimeout(100);
      const scoreOff = await score(page);
      await page.mouse.click(5, 5);
      await page.keyboard.press("ArrowUp");
      assert.equal(await score(page), scoreOff, "arrow keys leave the score alone once the visitor has moved on");
      assert.deepEqual(errors, [], "no page errors");
      await context.close();
    }

    {
      const { context, page } = await start(browser);
      await page.route("**/try.html", route => route.request().resourceType() === "fetch" ? route.abort() : route.continue());
      await page.goto(url, { waitUntil: "networkidle" });
      await Promise.all([page.waitForURL("**/try.html", { timeout: 10000 }), page.getByRole("link", { name: "See sample coaching" }).click()]);
      await context.close();
    }

    {
      const { context, page, errors, demoRequests } = await start(browser, { viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true });
      await page.goto(url, { waitUntil: "networkidle" });
      assert.equal(demoRequests.length, 0, "phones don't download the demo up front either");
      await page.getByRole("link", { name: "See sample coaching" }).tap();
      await page.locator("#iphone-demo .pr-native-section-title", { hasText: "Coaching Insights" }).waitFor({ state: "visible", timeout: 15000 });
      const widths = await page.evaluate(() => [document.documentElement.scrollWidth, innerWidth]);
      assert.ok(widths[0] <= widths[1], `no sideways scroll on a phone (${widths})`);
      assert.equal(await page.locator("#iphone-demo .phone-body").evaluate(node => getComputedStyle(node).overscrollBehaviorY), "auto", "scrolling can leave the simulated phone");
      assert.deepEqual(errors, [], "no page errors");
      await context.close();
    }
    await checkMobileQr(browser, url);
    await checkClubFormats(browser, url);
    console.log("home, mobile QR and club-format demo QA passed");
  } finally {
    await browser.close();
    server.close();
  }
}

run().catch(error => { console.error(error); process.exit(1); });
