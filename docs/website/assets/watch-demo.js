/* ==========================================================================
   DeuceMate — browser playground for the Apple Watch scorer.

   The scoring rules below are a faithful, dependency-free JavaScript port of
   the app's shared Swift engine:
     Packages/DeuceMateCore/Sources/DeuceMateCore/Scoring/ScoringEngine.swift
     Packages/DeuceMateCore/Sources/DeuceMateCore/Models/ScoreTypes.swift
   Points, games, sets, tiebreaks, super tiebreaks, server rotation,
   side-changes and all eight formats — including doubles' four-player service
   rotation — mirror the real engine so the experience matches the app.
   ========================================================================== */
(function () {
  "use strict";

  // Mirror Core immutable session metadata, full-history marker coordinates and
  // conservative physiological continuity. No app-visibility inference.
  var sessions = {
    merge: function(a,b) {
      var byID=new Map();(a||[]).concat(b||[]).forEach(function(event){var old=byID.get(event.id),key=function(e){return [e.resumedAt,e.pausedAt==null?-Infinity:e.pausedAt,String(e.precedingPointID||"")];};if(!old){byID.set(event.id,Object.assign({},event));return;}var x=key(old),y=key(event);for(var i=0;i<x.length;i++){if(x[i]===y[i])continue;if(x[i]<y[i])byID.set(event.id,Object.assign({},event));break;}});
      return Array.from(byID.values()).sort(function(a,b){return a.resumedAt-b.resumedAt||String(a.id).localeCompare(String(b.id));});
    },
    markers: function(record,points) {points=points||record.stats||[];return sessions.merge([],record.resumeEvents).map(function(event){var index=null;if(event.precedingPointID!=null){var matches=[];points.forEach(function(point,i){if(point.id===event.precedingPointID)matches.push(i);});if(matches.length===1)index=matches[0]+1;}else{index=points.findIndex(function(point){return point.timestamp>=event.resumedAt;});if(index<0)index=points.length;}return{event:event,beforePointIndex:index};});},
    indices: function(record,points) {points=points||record.stats||[];var markers=sessions.markers(record,points);return points.map(function(_,i){return markers.some(function(m){return m.beforePointIndex==null;})?i:markers.filter(function(m){return m.beforePointIndex<=i;}).length;});},
    breakSeconds: function(event) {return event.pausedAt!=null&&event.resumedAt>=event.pausedAt?(event.resumedAt-event.pausedAt)/1000:null;},
    breakDescription: function(seconds) {var n=Math.max(0,Math.floor(seconds));if(n>=86400){n=Math.floor(n/86400);return n+(n===1?" day":" days");}if(n>=3600){n=Math.floor(n/3600);return n+(n===1?" hour":" hours");}return n>=60?Math.floor(n/60)+" min":n+" sec";},
    description: function(record,format) {if(!(record.resumeEvents||[]).length)return[];format=format||function(ms){return new Date(ms).toLocaleString([], {dateStyle:"medium",timeStyle:"short"});};var lines=["Started "+format(record.startTime)];sessions.merge([],record.resumeEvents).forEach(function(event){var seconds=sessions.breakSeconds(event);lines.push((event.pausedAt==null?"":"Parked "+format(event.pausedAt)+"; ")+"Resumed "+format(event.resumedAt)+" · "+(seconds==null?"Break duration unknown":"Break: "+sessions.breakDescription(seconds)));});if(record.parkedAt!=null)lines.push("Parked "+format(record.parkedAt));if(record.endTime!=null)lines.push("Finished "+format(record.endTime));if(record.elapsed>0)lines.push("Recorded play time: "+Math.floor(record.elapsed/60)+" min");return lines;},
    webEvents: function(record,points) {points=points||record.stats||[];return sessions.markers(record,points).map(function(marker){var e=marker.event,index=marker.beforePointIndex,seconds=sessions.breakSeconds(e),label="Resumed · "+new Date(e.resumedAt).toLocaleString([], {dateStyle:"medium",timeStyle:"short"}),detail=seconds==null?"Break duration unknown":"Break: "+sessions.breakDescription(seconds);return{id:e.id,resumedAt:new Date(e.resumedAt).toISOString(),pausedAt:e.pausedAt==null?null:new Date(e.pausedAt).toISOString(),beforePointIndex:index,setIndex:index!=null&&index<points.length?points[index].setIndex:null,breakSeconds:seconds,label:label,detail:detail,accessibilityLabel:label+(index==null?", point boundary unknown":index<points.length?", before recorded point "+(index+1):", awaiting a recorded point")+", "+detail};});}
  };
  window.DeuceMateSessions = sessions;

  // Mirror Core MatchChronology; this is display recency, never merge authority.
  var chronology = {
    inProgress: function (r) { return r.endTime == null && r.iWon == null; },
    activity: function (r) { var points = [r.startTime,r.parkedAt].concat((r.stats || []).map(function (p) { return p.timestamp; }), (r.resumeEvents || []).map(function(e){return e.resumedAt;})).filter(Number.isFinite); return Math.max.apply(null, points); },
    date: function (r) { return chronology.inProgress(r) ? chronology.activity(r) : (r.endTime == null ? r.startTime : r.endTime); },
    label: function (r) { return chronology.inProgress(r) ? ((r.stats || []).length || (r.resumeEvents || []).length || r.parkedAt!=null ? "Last activity" : "Started") : r.endTime == null ? "Played" : "Finished"; },
    newest: function (a, b) { return chronology.date(b) - chronology.date(a) || String(a.id).localeCompare(String(b.id)); },
    oldest: function (a, b) { return chronology.date(a) - chronology.date(b) || String(a.id).localeCompare(String(b.id)); },
    describe: function (r, format) { format = format || function (ms) { return new Date(ms).toLocaleString([], { dateStyle: "medium", timeStyle: "short" }); }; var main = chronology.label(r) + " " + format(chronology.date(r)); return new Date(r.startTime).toDateString() === new Date(chronology.date(r)).toDateString() ? main : "Started " + format(r.startTime) + " · " + main; }
  };
  window.DeuceMateChronology = chronology;

  /* ---- Format configs (mirror MatchFormat.config in ScoreTypes.swift) ---- */
  function cfgFor(format) {
    switch (format) {
      case "standard":
        return base({ setsToWin: 2, playRegularSets: true, regularSetTiebreakPoints: 7, finalSetStyle: "superTiebreak", finalSetTiebreakPoints: 10, isEndless: false });
      case "bestOf3FullFinalSet":
        return base({ setsToWin: 2, playRegularSets: true, regularSetTiebreakPoints: 7, finalSetStyle: "fullSetWithTiebreak", finalSetTiebreakPoints: 7, isEndless: false });
      case "superTiebreak":
        return base({ setsToWin: 1, playRegularSets: false, regularSetTiebreakPoints: 10, finalSetStyle: "superTiebreak", finalSetTiebreakPoints: 10, isEndless: false });
      case "perpetualSuperTiebreak":
        return base({ setsToWin: 1, playRegularSets: false, regularSetTiebreakPoints: 10, finalSetStyle: "superTiebreak", finalSetTiebreakPoints: 10, isEndless: true });
      case "quick4Games":
        return base({ setsToWin: 1, playRegularSets: true, regularSetWinAtGames: 3, regularSetTiebreakAtGames: 2, regularSetTiebreakPoints: 1, finalSetStyle: "fullSetWithTiebreak", finalSetTiebreakPoints: 1, tiebreakRequiresTwoPointLead: false, isEndless: false });
      case "shortSets":
        return base({ setsToWin: 1, playRegularSets: true, regularSetWinAtGames: 4, regularSetTiebreakAtGames: 4, regularSetTiebreakPoints: 7, finalSetStyle: "fullSetWithTiebreak", finalSetTiebreakPoints: 7, tiebreakRequiresTwoPointLead: true, noAdScoring: true, isEndless: false });
      case "fast4":
        return base({ setsToWin: 1, playRegularSets: true, regularSetWinAtGames: 4, regularSetTiebreakAtGames: 3, regularSetTiebreakPoints: 5, finalSetStyle: "fullSetWithTiebreak", finalSetTiebreakPoints: 5, tiebreakRequiresTwoPointLead: false, noAdScoring: true, isEndless: false });
      case "perpetualPoints":
        return base({ setsToWin: 1, playRegularSets: false, regularSetTiebreakPoints: 10, finalSetStyle: "superTiebreak", finalSetTiebreakPoints: 10, isEndless: true, disablesPointTracking: true, fixedDeuceSide: true });
      default:
        return cfgFor("standard");
    }
  }
  function base(o) {
    return {
      setsToWin: o.setsToWin,
      playRegularSets: o.playRegularSets,
      regularSetWinAtGames: o.regularSetWinAtGames != null ? o.regularSetWinAtGames : 6,
      regularSetTiebreakAtGames: o.regularSetTiebreakAtGames != null ? o.regularSetTiebreakAtGames : 6,
      regularSetTiebreakPoints: o.regularSetTiebreakPoints,
      finalSetStyle: o.finalSetStyle,
      finalSetTiebreakPoints: o.finalSetTiebreakPoints,
      tiebreakRequiresTwoPointLead: o.tiebreakRequiresTwoPointLead != null ? o.tiebreakRequiresTwoPointLead : true,
      noAdScoring: !!o.noAdScoring,
      isEndless: o.isEndless,
      disablesPointTracking: !!o.disablesPointTracking,
      fixedDeuceSide: !!o.fixedDeuceSide,
      get regularSetTiebreakWinAtGames() { return this.regularSetTiebreakAtGames + 1; }
    };
  }

  function newSet(isTieBreak) {
    return { gamesMe: 0, gamesOpponent: 0, isTieBreak: !!isTieBreak, tieBreakPointsMe: 0, tieBreakPointsOpponent: 0 };
  }
  function lastSet(state) { return state.sets[state.sets.length - 1]; }
  function other(p) { return p === "me" ? "opponent" : "me"; }

  /* ---- Doubles (plan §Phase 6, mirrors DoublesServer in ScoreTypes.swift):
     four individual servers, two per team. `.team` and `.displayName`. ---- */
  var DOUBLES_TEAM = { me: "me", partner: "me", opponentS1: "opponent", opponentS2: "opponent" };
  var DOUBLES_DISPLAY_NAME = { me: "Me", partner: "Partner", opponentS1: "S1", opponentS2: "S2" };
  function clone(state) { var copy = JSON.parse(JSON.stringify(state)); copy.cfg = state.cfg; return copy; }

  /* ---- Pure helpers (mirror ScoringEngine static functions) ---- */
  function isNormalSetComplete(cfg, gm, go) {
    var diff = Math.abs(gm - go);
    var tbWin = cfg.regularSetTiebreakWinAtGames;
    return ((gm >= cfg.regularSetWinAtGames || go >= cfg.regularSetWinAtGames) && diff >= 2) || gm === tbWin || go === tbWin;
  }
  function tiebreakTargetPoints(index, setScores, cfg) {
    if (!cfg.playRegularSets) return cfg.finalSetTiebreakPoints;
    var completedBefore = 0;
    for (var i = 0; i < index && i < setScores.length; i++) {
      var s = setScores[i];
      if (isNormalSetComplete(cfg, s.gamesMe, s.gamesOpponent)) completedBefore++;
    }
    var isDeciding = completedBefore >= cfg.setsToWin * 2 - 2;
    return isDeciding ? cfg.finalSetTiebreakPoints : cfg.regularSetTiebreakPoints;
  }
  /* ---- Mirrors ScoreTypes.swift's isDecidingSuperTiebreak(setIndex:): true
     only for the single deciding tiebreak-only set of a regular multi-set
     match whose final set is a super tiebreak (e.g. "standard" format's set
     index 2). Always false for formats where every set is already a
     tiebreak (playRegularSets: false) — those stay "S1"/"S2" in the stats
     view's set filter, "TB" is reserved for the deciding-set case. ---- */
  function isDecidingSuperTiebreak(cfg, setIndex) {
    return !!cfg.playRegularSets && cfg.finalSetStyle === "superTiebreak" && setIndex === cfg.setsToWin * 2 - 2;
  }
  function isTiebreakComplete(me, opp, target, cfg) {
    var reached = me >= target || opp >= target;
    if (!cfg.tiebreakRequiresTwoPointLead) return reached;
    return reached && Math.abs(me - opp) >= 2;
  }
  function completedSets(state) {
    var cfg = state.cfg, out = [];
    for (var i = 0; i < state.sets.length; i++) {
      var s = state.sets[i];
      if (s.isTieBreak) {
        var target = tiebreakTargetPoints(i, state.sets, cfg);
        if (isTiebreakComplete(s.tieBreakPointsMe, s.tieBreakPointsOpponent, target, cfg)) out.push(s);
      } else if (isNormalSetComplete(cfg, s.gamesMe, s.gamesOpponent)) {
        out.push(s);
      }
    }
    return out;
  }
  function setsWon(state, who) {
    return completedSets(state).filter(function (s) {
      return who === "me" ? s.gamesMe > s.gamesOpponent : s.gamesOpponent > s.gamesMe;
    }).length;
  }
  function isMatchComplete(state) {
    var cfg = state.cfg;
    if (cfg.isEndless) return false;
    var done = completedSets(state);
    if (!cfg.playRegularSets) return done.length > 0;
    return setsWon(state, "me") >= cfg.setsToWin || setsWon(state, "opponent") >= cfg.setsToWin;
  }
  function matchWinner(state) {
    var cfg = state.cfg, done = completedSets(state);
    if (!done.length || cfg.isEndless) return null;
    if (!cfg.playRegularSets) {
      var tb = done[done.length - 1];
      return tb.tieBreakPointsMe > tb.tieBreakPointsOpponent ? "me" : "opponent";
    }
    if (setsWon(state, "me") >= cfg.setsToWin) return "me";
    if (setsWon(state, "opponent") >= cfg.setsToWin) return "opponent";
    return null;
  }
  function isBreakPoint(state) {
    if (!state.currentServer) return false;
    if (lastSet(state) && lastSet(state).isTieBreak) return false;
    var sp = state.currentServer === "me" ? state.currentPointsMe : state.currentPointsOpponent;
    var rp = state.currentServer === "me" ? state.currentPointsOpponent : state.currentPointsMe;
    return rp >= 3 && (state.cfg && state.cfg.noAdScoring ? rp >= sp : rp > sp);
  }
  function receiverChoosesServiceSide(state) {
    if (!state || !state.currentServer || !state.cfg || !state.cfg.noAdScoring || isMatchComplete(state)) return false;
    if (lastSet(state) && lastSet(state).isTieBreak) return false;
    return state.currentPointsMe === 3 && state.currentPointsOpponent === 3;
  }

  function isDeuceSide(state) {
    if (state.cfg.fixedDeuceSide) return true;
    var set = lastSet(state);
    if (set && set.isTieBreak) return state.pointCountInTiebreak % 2 === 0;
    return (state.currentPointsMe + state.currentPointsOpponent) % 2 === 0;
  }

  /* ---- The reducer (mirrors ScoringEngine.Engine.updateScore) ---- */
  function pointWon(prev, player) {
    if (!prev.currentServer || !prev.sets.length) return { state: prev, events: [] };
    var state = clone(prev); // clone() re-attaches the (stateless) cfg
    var events = [];
    updateScore(state, player, events);
    return { state: state, events: events };
  }

  function updateScore(state, player, events) {
    var set = state.sets.pop();
    if (set.isTieBreak) { updateTiebreak(state, set, player, events); return; }

    var pm = state.currentPointsMe, po = state.currentPointsOpponent;
    if (player === "me") pm++; else po++;

    var noAd = !!(state.cfg && state.cfg.noAdScoring);
    if (pm >= 4 && (noAd || pm - po >= 2)) { gameWon(state, "me", set, events); }
    else if (po >= 4 && (noAd || po - pm >= 2)) { gameWon(state, "opponent", set, events); }
    else {
      state.currentPointsMe = pm; state.currentPointsOpponent = po;
      state.sets.push(set);
      events.push({ t: "point" });
    }
  }

  function gameWon(state, player, set, events) {
    if (player === "me") set.gamesMe++; else set.gamesOpponent++;
    var totalGames = set.gamesMe + set.gamesOpponent;
    state.gameCount++;
    state.currentServer = other(state.currentServer);
    // Mirrors ScoringEngine.swift's gameWon: doubles rotation advances in
    // lock-step with the team flip above, every game, UNLESS a "Who serves
    // next?" decision is still pending (the very first game after Opponent
    // was chosen to serve first) -- the rotation stays pinned at index 0
    // until resolveDoublesTeamServer() runs.
    if (state.matchType === "doubles" && state.doublesServiceOrder.length && !state.needsDoublesTeamServerDecision) {
      state.doublesServiceIndex = (state.doublesServiceIndex + 1) % state.doublesServiceOrder.length;
      state.doublesServer = state.doublesServiceOrder[state.doublesServiceIndex];
    }

    var cfg = state.cfg, tbAt = cfg.regularSetTiebreakAtGames;
    if (set.gamesMe === tbAt && set.gamesOpponent === tbAt) {
      set.isTieBreak = true; set.tieBreakPointsMe = 0; set.tieBreakPointsOpponent = 0;
      state.pointCountInTiebreak = 0;
      state.tiebreakStartServer = state.currentServer;
      state.tiebreakFirstPointReceiver = other(state.currentServer);
      if (state.matchType === "doubles") state.doublesTiebreakStartIndex = state.doublesServiceIndex;
      var isSingleSuddenDeath = !cfg.tiebreakRequiresTwoPointLead && cfg.regularSetTiebreakPoints === 1;
      events.push({
        t: "changeover", symbol: "Tiebreak 🔁 🎾",
        reason: isSingleSuddenDeath ? "suddenDeathBegins" : "tiebreakBegins", games: tbAt
      });
      state.sets.push(set);
      return;
    } else if (isNormalSetComplete(cfg, set.gamesMe, set.gamesOpponent)) {
      completeSet(state, player, set, events);
      sideChangeAfterSet(totalGames, events);
      if (lastSet(state) && lastSet(state).isTieBreak) {
        state.tiebreakStartServer = state.currentServer;
        state.tiebreakFirstPointReceiver = other(state.currentServer);
        if (state.matchType === "doubles") state.doublesTiebreakStartIndex = state.doublesServiceIndex;
      }
      return;
    }

    state.currentPointsMe = 0; state.currentPointsOpponent = 0;
    events.push({ t: "gameWon", winner: player });
    // Mirrors handleSideChangesAfterGame (ScoringEngine.swift): no event for
    // the very first game of a set (0 games played before it).
    if (totalGames > 0) {
      events.push(totalGames % 2 === 1
        ? { t: "changeover", symbol: "🔁 👥", reason: "oddGames" }
        : { t: "changeover", symbol: "🔁 🎾", reason: "evenGames" });
    }
    state.sets.push(set);
  }

  function updateTiebreak(state, set, player, events) {
    if (player === "me") set.tieBreakPointsMe++; else set.tieBreakPointsOpponent++;
    state.pointCountInTiebreak++;

    if (state.tiebreakStartServer) {
      var start = state.tiebreakStartServer, oth = other(start), pn = state.pointCountInTiebreak, s;
      if (pn === 1) s = start;
      else if (state.cfg.fixedDeuceSide) s = pn % 2 === 1 ? start : oth;
      else { var pair = Math.floor((pn - 2) / 2); s = pair % 2 === 0 ? oth : start; }
      state.lastTiebreakPointServer = s;
    }

    var me = set.tieBreakPointsMe, opp = set.tieBreakPointsOpponent;
    var cfg = state.cfg;
    var target = tiebreakTargetPoints(state.sets.length, state.sets.concat([set]), cfg);

    if (!cfg.isEndless && isTiebreakComplete(me, opp, target, cfg)) {
      if (cfg.playRegularSets) {
        if (me > opp) set.gamesMe = cfg.regularSetTiebreakWinAtGames;
        else set.gamesOpponent = cfg.regularSetTiebreakWinAtGames;
      }
      // Mirrors handleSideChangesAfterTiebreakSetEnd (ScoringEngine.swift):
      // read before completeSet/the tiebreak-state reset below clear them.
      var totalGamesTB = set.gamesMe + set.gamesOpponent;
      var playersChangeTB = totalGamesTB % 2 === 1;
      var lastBallHolder = state.lastTiebreakPointServer;
      var nextServer = state.tiebreakFirstPointReceiver;
      completeSet(state, me > opp ? "me" : "opponent", set, events);
      sideChangeAfterTiebreakSet(totalGamesTB, playersChangeTB, lastBallHolder, nextServer, events);
      if (state.tiebreakFirstPointReceiver) state.currentServer = state.tiebreakFirstPointReceiver;
      // Doubles: the next set's starting server is whoever comes right after
      // the player who started THIS tiebreak (doublesTiebreakStartIndex+1) --
      // not wherever the rotation happened to land on the tiebreak's last
      // point (mirrors ScoringEngine.swift's tiebreak-set-end handoff).
      if (state.matchType === "doubles" && state.doublesServiceOrder.length) {
        state.doublesServiceIndex = (state.doublesTiebreakStartIndex + 1) % state.doublesServiceOrder.length;
        state.doublesServer = state.doublesServiceOrder[state.doublesServiceIndex];
      }
      state.tiebreakStartServer = null; state.tiebreakFirstPointReceiver = null;
      if (lastSet(state) && lastSet(state).isTieBreak) {
        state.tiebreakStartServer = state.currentServer;
        state.tiebreakFirstPointReceiver = other(state.currentServer);
        if (state.matchType === "doubles") state.doublesTiebreakStartIndex = state.doublesServiceIndex;
      }
      return;
    }

    events.push({ t: "tiebreakPoint" });
    // Mirrors updateTiebreak's changeover branch (ScoringEngine.swift ~L371-381):
    // the 6-point boundary wins and is skipped for fixedDeuceSide formats, so
    // Perpetual Points falls straight to the odd-point branch every odd point.
    if (!cfg.fixedDeuceSide && state.pointCountInTiebreak % 6 === 0) {
      events.push({ t: "changeover", symbol: "🔁 🎾 👥", reason: "tiebreakSixPoints" });
    } else if (state.pointCountInTiebreak % 2 === 1) {
      events.push({ t: "changeover", symbol: "🔁 🎾", reason: "tiebreakOddPoint" });
    }
    advanceTiebreakServer(state);
    state.sets.push(set);
  }

  function advanceTiebreakServer(state) {
    var start = state.tiebreakStartServer; if (!start) return;
    var oth = other(start), np = state.pointCountInTiebreak + 1;
    if (np === 1) state.currentServer = start;
    else if (state.cfg.fixedDeuceSide) state.currentServer = np % 2 === 1 ? start : oth;
    else { var pair = Math.floor((np - 2) / 2); state.currentServer = pair % 2 === 0 ? oth : start; }

    // Doubles tiebreak serving (mirrors advanceTiebreakServerForNextPoint,
    // ScoringEngine.swift): walks the 4-slot rotation from
    // doublesTiebreakStartIndex using the same point-pair-parity shape as
    // the team-level formula above, just as an additive offset into the
    // array instead of a 2-value toggle. Gated on !needsDoublesTeamServerDecision,
    // same as gameWon's advance -- tiebreak-only formats (superTiebreak,
    // perpetualSuperTiebreak, perpetualPoints) never call gameWon at all, so
    // without this the "Who serves next?" ambiguity (which slot is "me" vs
    // "partner") would get silently walked past starting as early as point 2.
    if (state.matchType === "doubles" && state.doublesServiceOrder.length && !state.needsDoublesTeamServerDecision) {
      var offset;
      if (state.cfg.fixedDeuceSide) offset = np - 1;
      else offset = np === 1 ? 0 : (Math.floor((np - 2) / 2) + 1);
      var idx = (state.doublesTiebreakStartIndex + offset) % state.doublesServiceOrder.length;
      state.doublesServiceIndex = idx;
      state.doublesServer = state.doublesServiceOrder[idx];
    }
  }

  function completeSet(state, winner, finishedSet, events) {
    state.sets.push(finishedSet);
    var cfg = state.cfg;
    if (!cfg.playRegularSets && !cfg.isEndless) {
      events.push({ t: "matchWon", winner: winner });
      state.currentPointsMe = 0; state.currentPointsOpponent = 0;
      return;
    }
    var won = setsWon(state, "me"), lost = setsWon(state, "opponent");
    var matchOver = won >= cfg.setsToWin || lost >= cfg.setsToWin;
    if (matchOver) {
      events.push({ t: "matchWon", winner: won >= cfg.setsToWin ? "me" : "opponent" });
    } else {
      events.push({ t: "setWon", winner: winner });
      var bothNeedOne = won === cfg.setsToWin - 1 && lost === cfg.setsToWin - 1;
      if (bothNeedOne && cfg.finalSetStyle === "superTiebreak") {
        state.pointCountInTiebreak = 0;
        state.sets.push(newSet(true));
      } else {
        state.sets.push(newSet(false));
      }
    }
    state.currentPointsMe = 0; state.currentPointsOpponent = 0;
  }

  // Mirrors handleSideChangesAfterSet (ScoringEngine.swift): a plain
  // (non-tiebreak) set completion — players change on an odd total, balls
  // move on an even total.
  function sideChangeAfterSet(totalGames, events) {
    events.push(totalGames % 2 === 1
      ? { t: "changeover", symbol: "🔁 👥", reason: "setCompletePlayers" }
      : { t: "changeover", symbol: "🔁 🎾", reason: "setCompleteBalls" });
  }

  // Mirrors handleSideChangesAfterTiebreakSetEnd (ScoringEngine.swift): a
  // tiebreak-decided set completion needs both whether players change ends
  // (same odd/even-total rule) AND whether the balls, now possibly on the
  // "wrong" side after that player swap, still need to move independently to
  // reach the next game's server. Without both tiebreak-serving-rotation
  // inputs (can't happen once a tiebreak has started and served at least one
  // point), falls back to the plain rule.
  function sideChangeAfterTiebreakSet(totalGames, playersChangeEnds, lastBallHolder, nextServer, events) {
    if (!lastBallHolder || !nextServer) { sideChangeAfterSet(totalGames, events); return; }
    var ballsOwnerAfterSwap = playersChangeEnds ? other(lastBallHolder) : lastBallHolder;
    var ballsNeedToMove = ballsOwnerAfterSwap !== nextServer;
    if (playersChangeEnds && ballsNeedToMove) {
      events.push({ t: "changeover", symbol: "🔁 🎾 👥", reason: "setCompletePlayersAndBalls" });
    } else if (playersChangeEnds) {
      events.push({ t: "changeover", symbol: "🔁 👥", reason: "setCompletePlayers" });
    } else if (ballsNeedToMove) {
      events.push({ t: "changeover", symbol: "🔁 🎾", reason: "setCompleteBalls" });
    }
    // (players don't change, balls already in place) -> no event, matching Swift.
  }

  /* ---- Initial state for a chosen format + first server ---- */
  function freshState(format, firstServer) {
    var cfg = cfgFor(format);
    var state = {
      cfg: cfg,
      format: format,
      sets: [],
      currentPointsMe: 0,
      currentPointsOpponent: 0,
      currentServer: firstServer,
      gameCount: 0,
      pointCountInTiebreak: 0,
      tiebreakStartServer: null,
      tiebreakFirstPointReceiver: null,
      lastTiebreakPointServer: null,
      // Doubles (plan §Phase 6, mirrors ScoreViewModel's doubles fields).
      // Always present, even for singles, so nothing downstream needs an
      // undefined check -- applyDoublesSetup() overwrites these for doubles.
      matchType: "singles",
      doublesServiceOrder: [],
      doublesServiceIndex: 0,
      doublesServer: null,
      needsDoublesTeamServerDecision: false,
      doublesTiebreakStartIndex: 0
    };
    if (!cfg.playRegularSets) {
      state.sets.push(newSet(true));
      state.tiebreakStartServer = firstServer;
      state.tiebreakFirstPointReceiver = other(firstServer);
    } else {
      state.sets.push(newSet(false));
    }
    return state;
  }

  /* ---- Doubles match setup (mirrors startDoublesMatch, ScoreViewModel.swift):
     call after freshState(format, DOUBLES_TEAM[doublesFirstServer]) so the
     regular team-level state (sets/tiebreak seeding) is already correct;
     this layers the 4-player rotation on top. `doublesFirstServer` is
     "me"|"partner"|"opponentS1" (the demo's 3-button picker never offers
     opponentS2 first, matching HomeView.swift). ---- */
  function applyDoublesSetup(state, doublesFirstServer) {
    state.matchType = "doubles";
    state.doublesServiceIndex = 0;
    state.needsDoublesTeamServerDecision = false;
    switch (doublesFirstServer) {
      case "me":
        state.doublesServiceOrder = ["me", "opponentS1", "partner", "opponentS2"];
        break;
      case "partner":
        state.doublesServiceOrder = ["partner", "opponentS1", "me", "opponentS2"];
        break;
      case "opponentS1":
        state.doublesServiceOrder = ["opponentS1", "me", "opponentS2", "partner"]; // provisional
        state.needsDoublesTeamServerDecision = true;
        break;
    }
    state.doublesServer = state.doublesServiceOrder[0];
    state.currentServer = DOUBLES_TEAM[doublesFirstServer];
    // If this format starts life already inside a tiebreak (superTiebreak
    // etc.), the doubles tiebreak-serving rotation needs its start index too
    // -- mirrors the same freshState branch that seeds tiebreakStartServer.
    if (!state.cfg.playRegularSets) state.doublesTiebreakStartIndex = state.doublesServiceIndex;
  }

  // Mirrors resolveDoublesTeamServer (ScoreViewModel.swift): answers the
  // "Who serves next?" decision after the opponents' provisional first game.
  function resolveDoublesTeamServer(state, chosenServer) {
    if (!state.needsDoublesTeamServerDecision) return;
    state.needsDoublesTeamServerDecision = false;
    if (chosenServer === "partner") {
      var firstServer = state.doublesServiceOrder[0];
      var otherOpponent = firstServer === "opponentS1" ? "opponentS2" : "opponentS1";
      state.doublesServiceOrder = [firstServer, "partner", otherOpponent, "me"];
    }
    // If "me" chosen: no rebuild needed, the provisional order already has
    // "me" at index 1.
    state.doublesServiceIndex = 1;
    state.doublesServer = state.doublesServiceOrder[1];
    state.currentServer = DOUBLES_TEAM[state.doublesServer];
  }

  /* ---- Display helpers ---- */
  var POINT_LABELS = ["0", "15", "30", "40"];
  function regularPointStrings(me, opp) {
    if (me >= 3 && opp >= 3) {
      if (me === opp) return ["40", "40"];
      return me > opp ? ["Ad", "40"] : ["40", "Ad"];
    }
    return [POINT_LABELS[Math.min(me, 3)], POINT_LABELS[Math.min(opp, 3)]];
  }

  /* Current-game point label for one player — mirrors ScoreViewModel.displayedScore
     (note the watch uses uppercase "AD"). */
  var POINT_DISPLAY = ["0", "15", "30", "40", "AD"];
  function watchPointLabel(state, player) {
    var last = lastSet(state);
    if (last && last.isTieBreak) {
      return String(player === "me" ? last.tieBreakPointsMe : last.tieBreakPointsOpponent);
    }
    var pm = state.currentPointsMe, po = state.currentPointsOpponent;
    if (pm >= 3 && po >= 3) {
      if (pm === po) return "40";
      if (pm > po) return player === "me" ? "AD" : "40";
      return player === "opponent" ? "AD" : "40";
    }
    return POINT_DISPLAY[Math.min(player === "me" ? pm : po, 4)];
  }

  /* Which set columns the scoreboard shows — mirrors ContentView.scoreboardSets:
     hide the deciding super-tiebreak set until the match is complete (its live
     points show in the point badge instead), and cap perpetual tiebreaks at 3. */
  function visibleSetIndices(state) {
    var cfg = state.cfg, n = state.sets.length, out = [];
    for (var i = 0; i < n; i++) {
      var set = state.sets[i];
      if (state.format === "perpetualSuperTiebreak") { if (i >= n - 3) out.push(i); continue; }
      var isThird = n === 3 && i === 2;
      var hideSuperTBBeforeComplete = isThird && set.isTieBreak && !isMatchComplete(state);
      var hideRegularThird = isThird && !set.isTieBreak && cfg.finalSetStyle === "superTiebreak";
      if (hideSuperTBBeforeComplete || hideRegularThird) continue;
      out.push(i);
    }
    return out;
  }

  var FORMAT_LABELS = {
    standard: "Best of 3",
    bestOf3FullFinalSet: "Best of 3 · full final set",
    superTiebreak: "10-point tiebreak",
    perpetualSuperTiebreak: "Perpetual tiebreak",
    quick4Games: "Quick 4 games",
    shortSets: "Short Sets",
    fast4: "FAST4",
    perpetualPoints: "Perpetual points"
  };

  /* ---- Changeover reason copy (plan §F, mirrors ScoreViewModel.swift's
     reason strings verbatim -- exact en-dash "–", not a hyphen). The two
     games-at-N-N cases interpolate the event's `games` field. ---- */
  var CHANGEOVER_REASON_TEXT = {
    oddGames: "Odd games – players change ends",
    evenGames: "Even games – balls change ends",
    setCompletePlayers: "Set complete – players change ends",
    setCompleteBalls: "Set complete – balls change ends",
    setCompletePlayersAndBalls: "Set complete – players & balls change ends",
    tiebreakSixPoints: "Every 6 tiebreak points – players & balls change ends",
    tiebreakOddPoint: "Odd tiebreak point – balls change ends"
  };
  function changeoverReasonText(change) {
    if (change.reason === "tiebreakBegins") return "Games at " + change.games + "-" + change.games + " – tiebreak begins";
    if (change.reason === "suddenDeathBegins") return "Games at " + change.games + "-" + change.games + " – sudden death point";
    return CHANGEOVER_REASON_TEXT[change.reason];
  }

  /* Expose the pure engine (handy for debugging and tests). */
  if (typeof window !== "undefined") {
    window.DeuceMateScoring = {
      freshState: freshState, pointWon: pointWon, isMatchComplete: isMatchComplete,
      matchWinner: matchWinner, completedSets: completedSets, isBreakPoint: isBreakPoint,
      regularPointStrings: regularPointStrings, lastSet: lastSet,
      isDecidingSuperTiebreak: isDecidingSuperTiebreak,
      applyDoublesSetup: applyDoublesSetup, resolveDoublesTeamServer: resolveDoublesTeamServer,
      leaderWhenStopped: leaderWhenStopped, nextSetRequiresEndsSwitch: nextSetRequiresEndsSwitch,
      receiverChoosesServiceSide: receiverChoosesServiceSide, isDeuceSide: isDeuceSide,
      cfgFor: cfgFor, tiebreakTargetPoints: tiebreakTargetPoints, isTiebreakComplete: isTiebreakComplete, setsWon: setsWon, FORMAT_LABELS: FORMAT_LABELS, clone: clone, changeoverReasonText: changeoverReasonText,
      DOUBLES_TEAM: DOUBLES_TEAM, DOUBLES_DISPLAY_NAME: DOUBLES_DISPLAY_NAME
    };
  }

  /* ====================================================================
     Controller / view  (supports multiple instances + compact/hero mode)
     ==================================================================== */
  /* ---- Mirrors ScoringEngine.leaderWhenStopped: who leads if play stops early
     (match score, then set score, then current game/tiebreak, then points);
     null = level = a draw. ---- */
  function leaderWhenStopped(state) {
    var w = matchWinner(state);
    if (w) return w;
    var cfg = state.cfg, done = completedSets(state), cur = lastSet(state);
    if (cfg.playRegularSets) {
      var wm = done.filter(function (s) { return s.gamesMe > s.gamesOpponent; }).length;
      var wo = done.filter(function (s) { return s.gamesOpponent > s.gamesMe; }).length;
      if (wm !== wo) return wm > wo ? "me" : "opponent";
      if (cur) {
        if (cur.gamesMe !== cur.gamesOpponent) return cur.gamesMe > cur.gamesOpponent ? "me" : "opponent";
        if (cur.isTieBreak && cur.tieBreakPointsMe !== cur.tieBreakPointsOpponent) return cur.tieBreakPointsMe > cur.tieBreakPointsOpponent ? "me" : "opponent";
      }
    } else {
      var tm = done.filter(function (s) { return s.tieBreakPointsMe > s.tieBreakPointsOpponent; }).length;
      var to = done.filter(function (s) { return s.tieBreakPointsOpponent > s.tieBreakPointsMe; }).length;
      if (tm !== to) return tm > to ? "me" : "opponent";
      if (cur && cur.tieBreakPointsMe !== cur.tieBreakPointsOpponent) return cur.tieBreakPointsMe > cur.tieBreakPointsOpponent ? "me" : "opponent";
    }
    if (state.currentPointsMe !== state.currentPointsOpponent) return state.currentPointsMe > state.currentPointsOpponent ? "me" : "opponent";
    return null;
  }

  /* ---- Mirrors ScoringEngine.nextSetRequiresEndsSwitch: the sticky reminder
     shown between sets. null = n/a, true = players switch, false = balls only. ---- */
  function nextSetRequiresEndsSwitch(state) {
    if (state.sets.length < 2) return null;
    var upcoming = state.sets[state.sets.length - 1];
    if (upcoming.isTieBreak || upcoming.gamesMe !== 0 || upcoming.gamesOpponent !== 0 ||
        state.currentPointsMe !== 0 || state.currentPointsOpponent !== 0) return null;
    var fin = state.sets[state.sets.length - 2];
    return (fin.gamesMe + fin.gamesOpponent) % 2 === 1;
  }

  /* ---- Stats body builders (shared by the live overlay and the history detail) ---- */
  function statsDivider() {
    var d = document.createElement("div");
    d.className = "stats-divider";
    return d;
  }
  var statsFocalLabel = "Me", statsOpponentLabel = "Opp";
  function statsSectionEl(title) {
    var sec = document.createElement("div");
    sec.className = "stats-section";
    if (title) {
      var h = document.createElement("div");
      h.className = "stats-section-title";
      var l = document.createElement("span"); l.className = "me"; l.textContent = statsFocalLabel;
      var m = document.createElement("span"); m.className = "mid"; m.textContent = title;
      var r = document.createElement("span"); r.className = "opp"; r.textContent = statsOpponentLabel;
      h.appendChild(l); h.appendChild(m); h.appendChild(r);
      sec.appendChild(h);
    }
    return sec;
  }
  function statsEmptyEl(text) {
    var div = document.createElement("div");
    div.className = "stats-empty";
    div.textContent = text;
    return div;
  }
  function statsSmallNote(text) {
    var p = document.createElement("div");
    p.className = "stats-note";
    p.textContent = text;
    return p;
  }

  // Percent rows (Serve/Return/Break Points/Pressure/Rally/Score States/
  // Aggression Index/Own Errors %) and raw-count rows (Winners/UE/FE/DF)
  // share the same centre-split-bar DOM shape; only the value text and the
  // fill fractions differ.
  function comparisonRowEl(label, meText, meSub, meFrac, oppText, oppSub, oppFrac, subtitle) {
    var row = document.createElement("div");
    row.className = "cmp-row";
    var lab = document.createElement("div");
    lab.className = "cmp-label";
    lab.textContent = label;
    row.appendChild(lab);
    if (subtitle) {
      var subt = document.createElement("div");
      subt.className = "cmp-subtitle";
      subt.textContent = subtitle;
      row.appendChild(subt);
    }

    var body = document.createElement("div");
    body.className = "cmp-body";
    var mev = document.createElement("span");
    mev.className = "cmp-val mev";
    mev.textContent = meText;
    var bar = document.createElement("div");
    bar.className = "splitbar";
    function half(cls, frac, sub) {
      var h = document.createElement("div");
      h.className = "cmp-half " + cls;
      var f = document.createElement("div");
      f.className = "fill";
      f.style.width = Math.round(frac * 100) + "%";
      h.appendChild(f);
      if (sub) {
        var l = document.createElement("span");
        l.className = "cmp-lab";
        l.textContent = sub;
        h.appendChild(l);
      }
      return h;
    }
    var sep = document.createElement("div");
    sep.className = "cmp-sep";
    bar.appendChild(half("me", meFrac, meSub)); bar.appendChild(sep); bar.appendChild(half("opp", oppFrac, oppSub));
    var oppv = document.createElement("span");
    oppv.className = "cmp-val oppv";
    oppv.textContent = oppText;
    body.appendChild(mev); body.appendChild(bar); body.appendChild(oppv);
    row.appendChild(body);
    return row;
  }

  function comparisonRow(label, meNum, meDen, oppNum, oppDen, subtitle) {
    var T = window.DeuceMateTracking;
    var m = T.formatPercentRow(meNum, meDen), o = T.formatPercentRow(oppNum, oppDen);
    return comparisonRowEl(label, m.text, m.sub, m.frac, o.text, o.sub, o.frac, subtitle);
  }
  function countComparisonRow(label, meCount, oppCount) {
    var fr = window.DeuceMateTracking.countComparisonFracs(meCount, oppCount);
    return comparisonRowEl(label, String(meCount), null, fr.meFrac, String(oppCount), null, fr.oppFrac);
  }
  // Three-column layout (mirrors MatchStatsView's ratio row: me.wueRatio /
  // centered title+caption / opp.wueRatio) -- not a comparisonRow, since
  // there's no meaningful bar for a ratio, but both sides still need to be
  // shown side by side per the Me-vs-Opp contract the rest of this view holds.
  function ratioRowEl(title, caption, meWinners, meUnforcedErrors, oppWinners, oppUnforcedErrors) {
    var T = window.DeuceMateTracking;
    var div = document.createElement("div");
    div.className = "stats-ratio";
    var meVal = document.createElement("span");
    meVal.className = "val me";
    meVal.textContent = T.winToUnforcedRatioText(meWinners, meUnforcedErrors);
    var mid = document.createElement("div");
    mid.className = "mid";
    var capTitle = document.createElement("div");
    capTitle.className = "cap-title";
    capTitle.textContent = title;
    var cap = document.createElement("div");
    cap.className = "cap";
    cap.textContent = caption;
    mid.appendChild(capTitle); mid.appendChild(cap);
    var oppVal = document.createElement("span");
    oppVal.className = "val opp";
    oppVal.textContent = T.winToUnforcedRatioText(oppWinners, oppUnforcedErrors);
    div.appendChild(meVal); div.appendChild(mid); div.appendChild(oppVal);
    return div;
  }

  function pointsWonSection(me, matchType) {
    var sec = statsSectionEl(null);
    var total = me.totalPoints, meWon = me.pointsWon, oppWon = total - meWon;
    var meFrac = total > 0 ? meWon / total : 0;

    var heads = document.createElement("div");
    heads.className = "pw-heads";
    var meSide = document.createElement("span"); meSide.className = "pw-side"; meSide.textContent = statsFocalLabel;
    var title = document.createElement("span"); title.className = "pw-title"; title.textContent = "Points Won";
    var oppSide = document.createElement("span"); oppSide.className = "pw-side"; oppSide.textContent = statsOpponentLabel;
    heads.appendChild(meSide); heads.appendChild(title); heads.appendChild(oppSide);

    var bar = document.createElement("div");
    bar.className = "pw-bar";
    var meSeg = document.createElement("div"); meSeg.className = "pw-seg me"; meSeg.style.width = (meFrac * 100) + "%";
    var oppSeg = document.createElement("div"); oppSeg.className = "pw-seg opp"; oppSeg.style.width = ((1 - meFrac) * 100) + "%";
    bar.appendChild(meSeg); bar.appendChild(oppSeg);

    var foot = document.createElement("div");
    foot.className = "pw-foot";
    var meFoot = document.createElement("span"); meFoot.className = "pw-side"; meFoot.textContent = meWon + " pts";
    var totalFoot = document.createElement("span"); totalFoot.className = "pw-total"; totalFoot.textContent = total + " total";
    var oppFoot = document.createElement("span"); oppFoot.className = "pw-side"; oppFoot.textContent = oppWon + " pts";
    foot.appendChild(meFoot); foot.appendChild(totalFoot); foot.appendChild(oppFoot);

    sec.appendChild(heads); sec.appendChild(bar); sec.appendChild(foot);
    return sec;
  }

  function outcomeBreakdownSection(me) {
    var sec = statsSectionEl("Outcome Breakdown");
    if (me.totalPoints <= me.uncategorizedCount) {
      sec.appendChild(statsEmptyEl("Outcome tracking not collected for this match."));
      return sec;
    }
    sec.appendChild(ratioRowEl("Win:Unforced Err", "aim for > 1.0",
      me.myWinners, me.myUnforcedErrors, me.opponentWinners, me.opponentUnforcedErrors));
    sec.appendChild(countComparisonRow("Winners", me.myWinners, me.opponentWinners));
    var errHead = document.createElement("div");
    errHead.className = "stats-subhead";
    errHead.textContent = "Errors";
    sec.appendChild(errHead);
    sec.appendChild(countComparisonRow("Unforced Errors", me.myUnforcedErrors, me.opponentUnforcedErrors));
    sec.appendChild(countComparisonRow("Forced Errors", me.myForcedErrors, me.opponentForcedErrors));
    sec.appendChild(countComparisonRow("Double Faults", me.myDoubleFaults, me.opponentDoubleFaults));
    sec.appendChild(comparisonRow("Aggression Index",
      me.myWinners, me.myWinners + me.myUnforcedErrors,
      me.opponentWinners, me.opponentWinners + me.opponentUnforcedErrors, "W ÷ (W + UE)"));
    sec.appendChild(comparisonRow("Own Errors %",
      me.myDoubleFaults + me.myUnforcedErrors, me.lostPoints,
      me.opponentDoubleFaults + me.opponentUnforcedErrors, me.pointsWon));
    if (me.uncategorizedCount > 0) sec.appendChild(statsSmallNote("(" + me.uncategorizedCount + " uncategorized)"));
    return sec;
  }

  function percentSection(title, rows) {
    var sec = statsSectionEl(title);
    rows.forEach(function (r) { sec.appendChild(comparisonRow(r[0], r[1], r[2], r[3], r[4])); });
    return sec;
  }

  function buildStatsContent(container, filtered, matchType) {
    statsFocalLabel = window.DeuceMateTracking.sideLabel(matchType, "me");
    statsOpponentLabel = window.DeuceMateTracking.sideLabel(matchType, "opponent");

    var T = window.DeuceMateTracking;
    var me = T.matchStatsSummary(filtered, "me");
    var opp = T.matchStatsSummary(filtered, "opponent");

    if (me.totalPoints > 0) container.appendChild(pointsWonSection(me, matchType));
    container.appendChild(outcomeBreakdownSection(me));
    if (matchType === "doubles" && me.totalPoints > me.uncategorizedCount) {
      var breakdown = T.doublesOutcomeBreakdown(filtered);
      var heading = document.createElement("div");
      heading.className = "stats-section-title";
      heading.textContent = "Outcomes by player";
      container.appendChild(heading);
      if (Object.keys(breakdown.counts).length) Object.entries(T.DOUBLES_PLAYERS).forEach(function (entry) {
        var details = document.createElement("details");
        var label = document.createElement("summary");
        label.textContent = entry[1];
        details.appendChild(label);
        Object.entries(T.DOUBLES_OUTCOMES).forEach(function (outcome) {
          var row = document.createElement("div");
          row.textContent = outcome[1] + " · " + ((breakdown.counts[entry[0]] || {})[outcome[0]] || 0);
          details.appendChild(row);
        });
        container.appendChild(details);
      });
      if (breakdown.unassigned) container.appendChild(statsEmptyEl(breakdown.unassigned + " outcomes without a player"));
    }


    container.appendChild(statsDivider());
    container.appendChild(percentSection("Serve", [
      ["1st Serve In", me.firstServeIn, me.firstServeTotal, opp.firstServeIn, opp.firstServeTotal],
      ["2nd Serve In", me.secondServeIn, me.secondServeTotal, opp.secondServeIn, opp.secondServeTotal],
      ["1st Serve Win", me.firstServeWins, me.firstServeIn, opp.firstServeWins, opp.firstServeIn],
      ["2nd Serve Win", me.secondServeWins, me.secondServeIn, opp.secondServeWins, opp.secondServeIn],
      ["DF Rate (2nd)", me.doubleFaults, me.secondServeTotal, opp.doubleFaults, opp.secondServeTotal]
    ]));

    container.appendChild(statsDivider());
    container.appendChild(percentSection("Return", [
      ["vs 1st Serve", me.returnWinsOnFirst, me.returnOppsOnFirst, opp.returnWinsOnFirst, opp.returnOppsOnFirst],
      ["vs 2nd Serve", me.returnWinsOnSecond, me.returnOppsOnSecond, opp.returnWinsOnSecond, opp.returnOppsOnSecond]
    ]));

    container.appendChild(statsDivider());
    container.appendChild(percentSection("Break Points", [
      ["BPs Won (Returner)", me.breakPointWins, me.breakPointOpps, opp.breakPointWins, opp.breakPointOpps],
      ["BPs Saved (Server)", me.breakPointsFaced - me.breakPointsLost, me.breakPointsFaced,
                              opp.breakPointsFaced - opp.breakPointsLost, opp.breakPointsFaced]
    ]));

    if (me.bigPointTotal > 0 && me.normalPointTotal > 0) {
      container.appendChild(statsDivider());
      container.appendChild(percentSection("Pressure vs Normal", [
        ["Big Points", me.bigPointWins, me.bigPointTotal, opp.bigPointWins, opp.bigPointTotal],
        ["Normal Points", me.normalPointWins, me.normalPointTotal, opp.normalPointWins, opp.normalPointTotal]
      ]));
    }

    if (me.rallyDepth.length) {
      container.appendChild(statsDivider());
      container.appendChild(percentSection("Rally Depth Won", me.rallyDepth.map(function (m, i) {
        var o = opp.rallyDepth[i];
        return ["@ " + T.ENDING_SHOT_LABELS[m.shot], m.wins, m.total, o.wins, o.total];
      })));
    }

    if (me.scoreStates.length) {
      container.appendChild(statsDivider());
      container.appendChild(percentSection("Score States", me.scoreStates.map(function (m, i) {
        var o = opp.scoreStates[i];
        return [m.label, m.wins, m.total, o.wins, o.total];
      })));
    }
  }


  function setServerIcon(node, isServer, showSecondBadge, doublesName) {
    if (!node) return;
    node.innerHTML = "";
    if (isServer) {
      node.appendChild(document.createTextNode("🎾"));
      node.setAttribute("aria-label", (doublesName ? "Serving: " + doublesName : "Serving") + (showSecondBadge ? ", second serve" : ""));
      node.removeAttribute("aria-hidden");
      node.classList.remove("idle");
      if (showSecondBadge) {
        var badge = document.createElement("span");
        badge.className = "w-2nd-badge";
        badge.textContent = "2";
        badge.setAttribute("aria-hidden", "true");
        node.appendChild(badge);
      }
      // Doubles server-name capsule (plan §Phase 6, mirrors serverIndicator's
      // DoublesServer.displayName capsule) -- positioned below the ball,
      // distinct from the 2nd-serve badge's top-trailing position, so the
      // two never collide.
      if (doublesName) {
        var capsule = document.createElement("span");
        capsule.className = "w-doubles-name";
        capsule.textContent = doublesName;
        capsule.setAttribute("aria-hidden", "true");
        node.appendChild(capsule);
      }
    } else {
      node.setAttribute("aria-hidden", "true");
      node.removeAttribute("aria-label");
      node.classList.add("idle");
    }
  }

  function buildCells(container, st, player) {
    if (!container) return;
    container.innerHTML = "";
    var cfg = st.cfg, tbOnly = !cfg.playRegularSets, n = st.sets.length;
    visibleSetIndices(st).forEach(function (i) {
      var set = st.sets[i];
      var isActive = i === n - 1;
      var games = player === "me" ? set.gamesMe : set.gamesOpponent;
      var tbPts = player === "me" ? set.tieBreakPointsMe : set.tieBreakPointsOpponent;
      // Standard's deciding super-tiebreak shows its POINTS (e.g. 10), not games.
      var isSuperTB = !tbOnly && set.isTieBreak && n === 3 && i === 2;
      var cell = document.createElement("span");
      cell.className = "w-cell" + (isActive ? " active" : "");
      if (tbOnly || isSuperTB) {
        cell.textContent = String(tbPts);
      } else {
        cell.textContent = String(games);
        // A finished regular tiebreak set shows its points as a superscript (e.g. 7⁴).
        if (set.isTieBreak && tbPts > 0 && !isActive) {
          var sup = document.createElement("sup");
          sup.textContent = String(tbPts);
          cell.appendChild(sup);
        }
      }
      container.appendChild(cell);
    });
  }


  window.DeuceMateWatchUI = { mount: initWatchDemo, buildCells: buildCells, setServerIcon: setServerIcon, watchPointLabel: watchPointLabel, DOUBLES_DISPLAY_NAME: DOUBLES_DISPLAY_NAME };

  window.DeuceMateStatsUI = {
    content: buildStatsContent, empty: statsEmptyEl, divider: statsDivider
  };

  function initWatchDemo(root) {
  if (root.__deuceMateApi) return root.__deuceMateApi;
  var compact = root.hasAttribute("data-compact");
  var useKeyboard = root.hasAttribute("data-keyboard");

  var el = {
    setup: root.querySelector("[data-setup]"),
    play: root.querySelector("[data-play]"),
    formatBtns: root.querySelectorAll("[data-format]"),
    serverBtns: root.querySelectorAll("[data-server]"),
    matchTypeBtns: root.querySelectorAll("[data-matchtype]"),
    singlesServerRow: root.querySelector("[data-singles-server]"),
    doublesServerRow: root.querySelector("[data-doubles-server]"),
    doublesServerBtns: root.querySelectorAll("[data-doubles-server-btn]"),
    doublesDecision: root.querySelector("[data-doubles-decision]"),
    doublesDecisionMe: root.querySelector("[data-doubles-decision-me]"),
    doublesDecisionPartner: root.querySelector("[data-doubles-decision-partner]"),
    start: root.querySelector("[data-start]"),
    screen: root.querySelector("[data-screen]"),
    toast: root.querySelector("[data-toast]"),
    meCells: root.querySelector("[data-me-cells]"),
    oppCells: root.querySelector("[data-opp-cells]"),
    mePts: root.querySelector("[data-me-pts]"),
    oppPts: root.querySelector("[data-opp-pts]"),
    meServer: root.querySelector("[data-me-server]"),
    oppServer: root.querySelector("[data-opp-server]"),
    meRow: root.querySelector("[data-me-row]"),
    oppRow: root.querySelector("[data-opp-row]"),
    card: root.querySelector(".w-card"),
    momentum: root.querySelector("[data-momentum]"),
    foot: root.querySelector("[data-foot]"),
    banner: root.querySelector("[data-banner]"),
    bannerTitle: root.querySelector("[data-banner-title]"),
    viewStats: root.querySelector("[data-view-stats]"),
    changeover: root.querySelector("[data-changeover]"),
    changeoverSymbol: root.querySelector("[data-changeover-symbol]"),
    changeoverReason: root.querySelector("[data-changeover-reason]"),
    changeoverOk: root.querySelector("[data-changeover-ok]"),
    firstGameHint: root.querySelector("[data-first-game-hint]"),
    undo: root.querySelector("[data-undo]"),
    reset: root.querySelector("[data-reset]"),
    again: root.querySelector("[data-again]"),
    ptMe: root.querySelector("[data-pt-me]"),
    ptOpp: root.querySelector("[data-pt-opp]"),
    trackToggle: root.querySelector("[data-track-toggle]"),
    secondServe: root.querySelector("[data-secondserve]"),
    sheet: root.querySelector("[data-sheet]"),
    stats: root.querySelector("[data-stats]"),
    statsClose: root.querySelector("[data-stats-close]"),
    statsToggle: root.querySelector("[data-stats-toggle]"),
    statsTitle: root.querySelector("[data-stats-title]"),
    statsFormat: root.querySelector("[data-stats-format]"),
    statsSetFilter: root.querySelector("[data-stats-setfilter]"),
    statsBody: root.querySelector("[data-stats-body]"),
    // Watch-app mode only (try.html): the rest of ContentView's layout.
    info: root.querySelector("[data-info]"),
    court: root.querySelector("[data-court]"),
    hr: root.querySelector("[data-hr]"),
    compass: root.querySelector("[data-compass]"),
    reminder: root.querySelector("[data-reminder]"),
    complete: root.querySelector("[data-complete]"),
    completeTitle: root.querySelector("[data-complete-title]"),
    completeStats: root.querySelector("[data-complete-stats]"),
    completeEnd: root.querySelector("[data-complete-end]")
  };
  // appMode: the demo is the whole watch app (home, setup, settings, history,
  // guide...) driven by watch-demo-app.js through root.__deuceMateApi, instead
  // of a bare scorer with a setup card.
  var appMode = root.hasAttribute("data-app");
  var appSettings = { compass: false, health: !root.hasAttribute("data-app") };
  function shellOpen() { return root.hasAttribute("data-shell-open"); }

  var chosenFormat = root.getAttribute("data-format") || "standard";
  var chosenServer = root.getAttribute("data-server") || "me";
  // Doubles (plan §Phase 6): "singles"|"doubles" and, for doubles, who
  // serves first -- "me"|"partner"|"opponentS1" (the setup picker's third
  // button is always "Opponent" -> opponentS1, mirrors HomeView.swift).
  var chosenMatchType = "singles";
  var chosenDoublesServer = "me";
  var state = null;
  var history = [];   // undo stack of prior states: {snapshot, momentum, secondServe, statsLen}
  var momentum = [];  // last point winners
  var toastTimer = null;
  // Point-outcome tracking (plan §A/§C). Default ON — the demo exists to show
  // this feature off, deliberately differing from the watch's off-default.
  // data-tracking="off" gives a scoring-only instance (the setup guide's
  // practice watch, which teaches scoring before point tracking).
  var trackingEnabled = root.getAttribute("data-tracking") !== "off";
  var isOnSecondServe = false;
  var stats = [];     // PointStat-shaped records (see watch-demo-tracking.js)
  var lastCardTapAt = 0;

  // Live stats overlay (plan §D, mirrors MatchStatsView.swift).
  var statsOpen = false;
  var statsSetFilter = null; // null = "All", else a set index

  // Changeover overlay (plan §F, mirrors ChangeoverAckOverlay): {symbol, reason}
  // while blocking for acknowledgement, else null. Queued behind the sheet via
  // the existing deferredToastTimer machinery -- applyEvents is the one place
  // that opens it, same choke point the sheet-commit delay already funnels through.
  var changeoverInfo = null;

  // First-game gesture hint (plan §G, mirrors ContentView's hasCompletedFirstGame).
  var hasCompletedFirstGame = false;

  // Footer elapsed timer (plan §G) and swipe/drag live-preview (plan §G).
  var matchStartTime = null;
  var matchCompletionTime = null;
  var footerTimer = null;
  var livePreviewTarget = null; // "me" | "opponent" | null, while a touch/pointer drag is past the threshold

  // Categorisation sheet (plan §B/§C, mirrors PointCategorySheet.swift).
  // sheetStep is 1|2|null; null means the sheet is closed and all normal
  // scoring input is live again.
  var pendingStat = null;      // PendingPointInfo-shaped, from buildPendingPoint()
  var sheetStep = null;
  var sheetOutcome = null;     // stashed outcome
  var sheetShot = null;        // shot chosen before the doubles player prompt
  var sheetBusy = false;       // true during the 0.4s commit beat (ignore taps)
  var sheetCommitTimer = null; // the commit-beat timeout, cancellable by New match
  var deferredEvents = null;   // pointWon() events, applied 0.4s after the sheet commits
  var deferredToastTimer = null;
  var deferredToastEvents = null; // events captured for deferredToastTimer (deferredEvents is already cleared by closeSheet() by the time the timer fires)

  function select(btns, attr, value) {
    btns.forEach(function (b) { b.setAttribute("aria-pressed", b.getAttribute(attr) === value ? "true" : "false"); });
  }

  if (el.formatBtns.length) {
    el.formatBtns.forEach(function (b) {
      b.addEventListener("click", function () { chosenFormat = b.getAttribute("data-format"); select(el.formatBtns, "data-format", chosenFormat); });
    });
    select(el.formatBtns, "data-format", chosenFormat);
  }
  if (el.serverBtns.length) {
    el.serverBtns.forEach(function (b) {
      b.addEventListener("click", function () { chosenServer = b.getAttribute("data-server"); select(el.serverBtns, "data-server", chosenServer); });
    });
    select(el.serverBtns, "data-server", chosenServer);
  }
  if (el.doublesServerBtns.length) {
    el.doublesServerBtns.forEach(function (b) {
      b.addEventListener("click", function () {
        chosenDoublesServer = b.getAttribute("data-doubles-server-btn");
        select(el.doublesServerBtns, "data-doubles-server-btn", chosenDoublesServer);
      });
    });
    select(el.doublesServerBtns, "data-doubles-server-btn", chosenDoublesServer);
  }
  if (el.matchTypeBtns.length) {
    el.matchTypeBtns.forEach(function (b) {
      b.addEventListener("click", function () {
        chosenMatchType = b.getAttribute("data-matchtype");
        select(el.matchTypeBtns, "data-matchtype", chosenMatchType);
        var isDoubles = chosenMatchType === "doubles";
        if (el.singlesServerRow) el.singlesServerRow.hidden = isDoubles;
        if (el.doublesServerRow) el.doublesServerRow.hidden = !isDoubles;
      });
    });
    select(el.matchTypeBtns, "data-matchtype", chosenMatchType);
  }

  if (el.start) el.start.addEventListener("click", startMatch);
  if (el.again) el.again.addEventListener("click", function (e) {
    // Without this, the click bubbles to el.screen's tap-to-score listener
    // *after* banner.hidden is already true (set below), so its guard no
    // longer blocks and the same click also scores a point.
    e.stopPropagation();
    el.banner.hidden = true;
    if (compact || !el.setup) { startMatch(); return; }
    el.play.hidden = true; el.setup.hidden = false;
  });
  if (el.undo) el.undo.addEventListener("click", undo);
  if (el.reset) el.reset.addEventListener("click", function () { startMatch(); });
  if (el.ptMe) el.ptMe.addEventListener("click", function () { award("me"); });
  if (el.ptOpp) el.ptOpp.addEventListener("click", function () { award("opponent"); });

  if (el.trackToggle) {
    el.trackToggle.setAttribute("aria-pressed", "true");
    el.trackToggle.addEventListener("click", function () {
      trackingEnabled = !trackingEnabled;
      el.trackToggle.setAttribute("aria-pressed", trackingEnabled ? "true" : "false");
      render();
    });
  }
  if (el.secondServe) el.secondServe.addEventListener("click", toggleSecondServe);
  if (el.statsToggle) el.statsToggle.addEventListener("click", toggleStatsButton);
  if (el.statsClose) el.statsClose.addEventListener("click", closeStats);

  /* Second-serve gesture (plan §A, mirrors toggleSecondServe/ContentView
     ~L163-169): scoped to the scoreboard card, not the whole watch face, so
     the tap-to-score zone stays the screen area outside it. A manual
     double-tap window (rather than the native `dblclick` event) matches
     mouse and touch identically. */
  if (el.card) {
    el.card.addEventListener("click", function (e) {
      e.stopPropagation();
      var now = Date.now();
      if (now - lastSwipeAt < 400) { lastCardTapAt = 0; return; }
      if (now - lastCardTapAt < 450) { lastCardTapAt = 0; toggleSecondServe(); } // a slower mouse double-click (OS default ~500 ms) must still count
      else { lastCardTapAt = now; }
    });
  }

  /* The sheet's own buttons (Undo point, outcome/ending-shot choices, back)
     clear sheetStep synchronously before the click finishes bubbling, so
     without this el.screen's guard below would miss it and also score a
     point on the same click — same class of bug as el.card above. */
  if (el.sheet) el.sheet.addEventListener("click", function (e) { e.stopPropagation(); });

  /* Same reasoning as el.sheet above: closing the overlay clears statsOpen
     synchronously before the click bubbles to el.screen's tap-to-score
     listener, which would otherwise misfire on the same click. */
  if (el.stats) el.stats.addEventListener("click", function (e) { e.stopPropagation(); });

  /* Click-drag scrolling for the stats body: the watch scrolls it with the Digital Crown or a finger,
     and a desktop pointer has neither (wheel/touch already scroll natively). */
  var statsScroller = appMode ? el.stats : el.statsBody; // the watch sheet is one ScrollView: header, set pills and rows scroll together
  if (statsScroller) {
    var statsDrag = null;
    statsScroller.addEventListener("pointerdown", function (e) {
      if (e.pointerType !== "mouse" || e.button !== 0) return;
      statsDrag = { y: e.clientY, top: statsScroller.scrollTop, id: e.pointerId, moved: false };
    });
    statsScroller.addEventListener("pointermove", function (e) {
      if (!statsDrag || e.pointerId !== statsDrag.id) return;
      if (!(e.buttons & 1)) { statsDrag = null; return; } // button released elsewhere: never scroll on a plain hover
      var dy = e.clientY - statsDrag.y;
      if (!statsDrag.moved && Math.abs(dy) < 4) return;
      if (!statsDrag.moved) { statsDrag.moved = true; try { statsScroller.setPointerCapture(e.pointerId); } catch (err) {} }
      statsScroller.scrollTop = statsDrag.top - dy;
    });
    var endStatsDrag = function (e) { if (statsDrag && e.pointerId === statsDrag.id) statsDrag = null; };
    statsScroller.addEventListener("pointerup", endStatsDrag);
    statsScroller.addEventListener("pointercancel", endStatsDrag);
  }

  /* Same reasoning again: the "OK" button clears changeoverInfo synchronously
     before the click bubbles to el.screen. */
  if (el.changeover) el.changeover.addEventListener("click", function (e) { e.stopPropagation(); });
  if (el.changeoverOk) el.changeoverOk.addEventListener("click", ackChangeover);
  if (el.completeEnd) el.completeEnd.addEventListener("click", function (e) {
    e.stopPropagation();
    if (api.hooks.endMatch) api.hooks.endMatch();
  });
  if (el.complete) el.complete.addEventListener("click", function (e) { e.stopPropagation(); });
  if (el.viewStats) el.viewStats.addEventListener("click", function (e) {
    e.stopPropagation();
    if (el.banner) el.banner.hidden = true;
    openStats();
  });

  /* "Who serves next?" (plan §Phase 6, mirrors DoublesTeamServerDecisionOverlay):
     same stopPropagation reasoning as the other overlays above. */
  if (el.doublesDecision) el.doublesDecision.addEventListener("click", function (e) { e.stopPropagation(); });
  if (el.doublesDecisionMe) el.doublesDecisionMe.addEventListener("click", function () {
    resolveDoublesTeamServer(state, "me");
    render();
  });
  if (el.doublesDecisionPartner) el.doublesDecisionPartner.addEventListener("click", function () {
    resolveDoublesTeamServer(state, "partner");
    render();
  });

  // Mirrors ContentView's `needsDoublesTeamServerDecision && gameCount > 0`
  // trigger for the overlay above -- extended for tiebreak-only formats
  // (superTiebreak, perpetualSuperTiebreak, perpetualPoints), which never
  // call gameWon at all, so gameCount alone would never surface the
  // decision. Those formats' equivalent boundary is the first tiebreak
  // point (the "me"/"partner" ambiguity is needed starting with point 2's
  // server, so it must resolve right after point 1).
  function doublesDecisionPending() {
    if (!state || state.matchType !== "doubles" || !state.needsDoublesTeamServerDecision) return false;
    return state.cfg.playRegularSets ? state.gameCount > 0 : state.pointCountInTiebreak > 0;
  }

  // True while any input that would change score/tracking state should be
  // blocked -- reused by the tap/swipe/keyboard handlers and by the
  // live-preview gating below (plan §UI state machine, extended with §F's
  // changeover overlay and §Phase 6's doubles decision).
  function scoringBlocked(remote) {
    return !state || (!remote && (shellOpen() || statsOpen)) || isMatchComplete(state) || !!sheetStep || !!changeoverInfo || doublesDecisionPending();
  }

  if (el.screen) {
    /* Tap zones on the watch face: top half = you, bottom half = opponent.
       Taps inside the scoreboard card are handled above and never score. */
    el.screen.addEventListener("click", function (e) {
      if (appMode) return; // the watch scores by swipe only (see pointer handlers below)
      if ((el.banner && !el.banner.hidden) || scoringBlocked()) return;
      var rect = el.screen.getBoundingClientRect();
      award((e.clientY - rect.top) < rect.height / 2 ? "me" : "opponent");
    });

    // Live-preview tint (plan §G, mirrors ContentView's livePreviewTarget):
    // vertical drag past the threshold previews Me/Opp; horizontal drag
    // (undo/stats) has no row to tint, so it just clears any preview.
    function previewFromDrag(dx, dy) {
      if (Math.abs(dx) > 40 && Math.abs(dx) > Math.abs(dy)) { setLivePreview(null); return; }
      setLivePreview(Math.abs(dy) > 40 ? (dy < 0 ? "me" : "opponent") : null);
    }
    function setLivePreview(target) {
      if (livePreviewTarget === target) return;
      livePreviewTarget = target;
      if (el.meRow) el.meRow.classList.toggle("live-preview", target === "me");
      if (el.oppRow) el.oppRow.classList.toggle("live-preview", target === "opponent");
    }

    /* Swipe support (up = you, down = opponent, left = undo, right = stats). */
    var touch = null;
    el.screen.addEventListener("touchstart", function (e) {
      if (appMode) return;
      touch = scoringBlocked() ? null : e.changedTouches[0];
    }, { passive: true });
    el.screen.addEventListener("touchmove", function (e) {
      if (appMode || !touch) return;
      var t = e.changedTouches[0];
      previewFromDrag(t.clientX - touch.clientX, t.clientY - touch.clientY);
    }, { passive: true });
    el.screen.addEventListener("touchend", function (e) {
      if (appMode) return;
      setLivePreview(null);
      if (!touch) return;
      var t = e.changedTouches[0], dx = t.clientX - touch.clientX, dy = t.clientY - touch.clientY;
      if (Math.abs(dx) > 40 && Math.abs(dx) > Math.abs(dy)) { if (dx < 0) undo(); else toggleStatsGesture(); touch = null; e.preventDefault(); return; }
      if (Math.abs(dy) > 40) { award(dy < 0 ? "me" : "opponent"); touch = null; e.preventDefault(); return; }
      touch = null;
    }, { passive: false });
    el.screen.addEventListener("touchcancel", function () { touch = null; setLivePreview(null); }, { passive: true });

    // Pointer-drag equivalent for desktop (plan §G): preview-only -- mouse
    // scoring stays exclusively on the click handler above (a native `click`
    // always follows `mouseup` regardless of drag distance, so triggering
    // award()/undo() from the drag itself would double-count the point).
    var mouseDrag = null;
    el.screen.addEventListener("mousedown", function (e) {
      if (appMode || e.button !== 0 || scoringBlocked()) return;
      mouseDrag = { x: e.clientX, y: e.clientY };
    });
    window.addEventListener("mousemove", function (e) {
      if (appMode || !mouseDrag) return;
      previewFromDrag(e.clientX - mouseDrag.x, e.clientY - mouseDrag.y);
    });
    window.addEventListener("mouseup", function () {
      if (!mouseDrag) return;
      mouseDrag = null;
      setLivePreview(null);
    });
  }

  /* appMode: one pointer-driven swipe for touch AND mouse, using the watch's
     own thresholds (ScoreInputAction.drag: >20 up/down scores, >20 left
     undoes, >40 and >2:1 right opens stats). A tap on the scoreboard never
     scores — only the double-tap second-serve gesture lives there. */
  var lastSwipeAt = 0;
  // Native ScoreInputHaptics: directionUp / directionDown / click, only after an applied input and only when
  // "Swipe vibration" (shared with the iPhone toggle) is on. Browsers rarely vibrate, so the screen also nudges.
  var swipeHaptic = function (action) {
    var sh = window.DeuceMateShell;
    if (!sh || !sh.settings || !sh.settings.swipeVibration || !el.screen) return;
    try { if (navigator.vibrate) navigator.vibrate(action === "win" ? [30] : action === "lose" ? [20, 40, 20] : [12]); } catch (err) {}
    el.screen.classList.remove("haptic-buzz"); void el.screen.offsetWidth; el.screen.classList.add("haptic-buzz");
    setTimeout(function () { el.screen.classList.remove("haptic-buzz"); }, 220);
  };
  if (appMode && el.screen) {
    el.screen.classList.add("app-mode");
    // Scale the face from its 184-point reference width, including on narrow screens.
    function setWatchScale() {
      var width = el.screen.getBoundingClientRect().width;
      if (width > 0) el.screen.style.setProperty("--pt", (width / 184) + "px");
    }
    setWatchScale();
    window.addEventListener("resize", setWatchScale);
    if (window.ResizeObserver) new ResizeObserver(setWatchScale).observe(el.screen);

    var previewing = null;
    var setPreview = function (target) {
      if (previewing === target) return;
      previewing = target;
      if (el.meRow) el.meRow.classList.toggle("live-preview", target === "me");
      if (el.oppRow) el.oppRow.classList.toggle("live-preview", target === "opponent");
    };
    var swipe = null;
    var swipeAction = function (dx, dy) {
      if (Math.abs(dx) > Math.abs(dy)) {
        if (dx < -20) return "undo";
        if (dx > 40 && Math.abs(dx) > 2 * Math.abs(dy)) return "stats";
      } else {
        if (dy < -20) return "win";
        if (dy > 20) return "lose";
      }
      return null;
    };
    var swipeScale = function () { var r = el.screen.getBoundingClientRect(); return 268 / Math.max(r.width, 1); };
    // After the match ends scoring is blocked, but the "Swipe for Stats" gesture must still work.
    var statsOnlyAfterMatch = function () {
      return !!state && !shellOpen() && isMatchComplete(state) && !sheetStep && !statsOpen && !changeoverInfo;
    };
    el.screen.addEventListener("pointerdown", function (e) {
      if (e.pointerType === "mouse" && e.button !== 0) return;
      if (scoringBlocked() && !statsOnlyAfterMatch()) { swipe = null; return; }
      // Capture is deferred to pointermove: capturing here would redirect the pointer-up/click away
      // from the scoreboard card and break its double-tap (2nd serve) detector.
      swipe = { x: e.clientX, y: e.clientY, id: e.pointerId, captured: false };
    });
    el.screen.addEventListener("pointermove", function (e) {
      if (!swipe || e.pointerId !== swipe.id) return;
      if (!swipe.captured && Math.hypot(e.clientX - swipe.x, e.clientY - swipe.y) > 8) {
        swipe.captured = true;
        try { el.screen.setPointerCapture(e.pointerId); } catch (err) {}
      }
      var k = swipeScale();
      var a = statsOnlyAfterMatch() ? null : swipeAction((e.clientX - swipe.x) * k, (e.clientY - swipe.y) * k);
      setPreview(a === "win" ? "me" : a === "lose" ? "opponent" : null);
    });
    var endSwipe = function (e, cancelled) {
      if (!swipe || e.pointerId !== swipe.id) return;
      var k = swipeScale(), dx = (e.clientX - swipe.x) * k, dy = (e.clientY - swipe.y) * k;
      swipe = null;
      setPreview(null);
      var afterMatch = statsOnlyAfterMatch();
      if (cancelled || (scoringBlocked() && !afterMatch)) return;
      var a = swipeAction(dx, dy);
      if (!a || (afterMatch && a !== "stats")) return;
      lastSwipeAt = Date.now();
      var hadHistory = history.length > 0;
      if (a === "win") { award("me"); swipeHaptic(a); }
      else if (a === "lose") { award("opponent"); swipeHaptic(a); }
      else if (a === "undo") { undo(); if (hadHistory) swipeHaptic(a); }
      else toggleStatsGesture();
    };
    el.screen.addEventListener("pointerup", function (e) { endSwipe(e, false); });
    el.screen.addEventListener("pointercancel", function (e) { endSwipe(e, true); });
  }

  /* Keyboard shortcuts (only on instances that opt in via data-keyboard).
     "R" (new match) is the sheet's one bypass — plan's Undo model: "'New
     match' / R likewise clears sheet + pending + stats." Everything else is
     blocked while a sheet is open (plan §UI state machine). */
  /* data-keyboard="scoped" (the home page): the keys belong to the page until
     the visitor is using the Watch, and go back once it's off screen, so they
     can still scroll past the demo. */
  var keyboardScoped = useKeyboard && root.getAttribute("data-keyboard") === "scoped";
  var keyboardEngaged = !keyboardScoped;
  if (keyboardScoped) {
    var keyboardArea = root.closest(".device-panel") || root;
    ["pointerdown", "focusin"].forEach(function (type) {
      document.addEventListener(type, function (e) { keyboardEngaged = keyboardArea.contains(e.target); }, true);
    });
  }
  if (useKeyboard) document.addEventListener("keydown", function (e) {
    if (e.target.closest && e.target.closest("#iphone-demo, input, textarea, select, dialog")) return;
    if (keyboardScoped) {
      var box = root.getBoundingClientRect();
      if (!keyboardEngaged || box.bottom < 0 || box.top > window.innerHeight) return;
    }
    if (!el.play || el.play.hidden || shellOpen()) return;
    if (e.key.toLowerCase() === "r" && !appMode) { startMatch(); e.preventDefault(); return; }
    if (doublesDecisionPending()) return; // real <button>s handle their own Enter/Space once focused
    if (changeoverInfo) {
      if (e.key === "Enter" || e.key === " ") { ackChangeover(); e.preventDefault(); }
      return;
    }
    if (statsOpen) {
      if (e.key === "Escape" || e.key === "ArrowLeft" || e.key.toLowerCase() === "s") { closeStats(); e.preventDefault(); }
      else if (statsScroller && (e.key === "ArrowDown" || e.key === "ArrowUp" || e.key === "PageDown" || e.key === "PageUp")) {
        var step = e.key.indexOf("Page") === 0 ? statsScroller.clientHeight * .8 : 40;
        statsScroller.scrollTop += (e.key === "ArrowDown" || e.key === "PageDown") ? step : -step;
        e.preventDefault();
      }
      return;
    }
    if (sheetStep) return;
    if (e.key === "ArrowUp") { award("me"); e.preventDefault(); }
    else if (e.key === "ArrowDown") { award("opponent"); e.preventDefault(); }
    else if (e.key === "ArrowLeft" || e.key === "Backspace" || e.key.toLowerCase() === "u") { undo(); e.preventDefault(); }
    else if (e.key === "2") { toggleSecondServe(); e.preventDefault(); }
    else if (e.key === "ArrowRight" || e.key.toLowerCase() === "s") { toggleStatsGesture(); e.preventDefault(); }
  });

  /* Guards mirror ScoreViewModel.toggleSecondServe: no-op when tracking is
     off, in Perpetual Points (disablesPointTracking), while the
     categorisation sheet, stats overlay, changeover overlay, or doubles
     decision is open, or once the match is complete. */
  function canToggleSecondServe(remote) {
    // A command from the iPhone is not blocked by what the Watch screen is showing (as in scoringBlocked).
    return !!state && (remote || (!shellOpen() && !statsOpen)) && !isMatchComplete(state) && trackingEnabled && !state.cfg.disablesPointTracking && !sheetStep && !changeoverInfo && !doublesDecisionPending();
  }
  function toggleSecondServe(remote) {
    if (!canToggleSecondServe(remote)) return;
    isOnSecondServe = !isOnSecondServe;
    render();
  }

  // Mirrors MatchStatsView's " · Singles"/" · Doubles" format-line suffix
  // (also used by the in-app footer).
  function matchTypeSuffix(st) {
    return st.matchType === "doubles" ? " · Doubles" : " · Singles";
  }

  function startMatch() {
    if (chosenMatchType === "doubles") {
      state = freshState(chosenFormat, DOUBLES_TEAM[chosenDoublesServer]);
      applyDoublesSetup(state, chosenDoublesServer);
    } else {
      state = freshState(chosenFormat, chosenServer);
    }
    history = [];
    momentum = [];
    isOnSecondServe = false;
    stats = [];
    statsOpen = false;
    statsSetFilter = null;
    pendingStat = null;
    sheetStep = null;
    sheetOutcome = null;
    sheetShot = null;
    sheetBusy = false;
    deferredEvents = null;
    changeoverInfo = null;
    hasCompletedFirstGame = false;
    if (sheetCommitTimer) { clearTimeout(sheetCommitTimer); sheetCommitTimer = null; }
    if (deferredToastTimer) { clearTimeout(deferredToastTimer); deferredToastTimer = null; }
    deferredToastEvents = null;
    if (el.banner) el.banner.hidden = true;
    if (el.setup) el.setup.hidden = true;
    el.play.hidden = false;
    showToast(null);

    matchStartTime = Date.now();
    recordStart = matchStartTime;
    resumeEvents = []; priorFakeActivity = {steps:0,kcal:0,elapsed:0,points:0};
    matchCompletionTime = null;
    resetClocks();
    if (footerTimer) clearInterval(footerTimer);
    footerTimer = setInterval(tickFooter, 1000);

    render();
  }

  /* ---- Match clock bookkeeping (appMode): per-set elapsed seconds feed the
     stats screens' "Duration" rows and the saved history record; the fake
     heart-rate/calorie readouts stand in for HealthKit, which a browser
     doesn't have. ---- */
  var resumeEvents = [], priorFakeActivity = {steps:0,kcal:0,elapsed:0,points:0};
  var recordStart = 0;   // a resumed match keeps its original start date
  var endedAt = null, curSetIdx = -1, curSetStartedAt = 0, setSeconds = {};
  var fakeHR = 118, fakeCompassWobble = 0;
  function resetClocks() {
    endedAt = null; curSetIdx = -1; curSetStartedAt = 0; setSeconds = {};
    fakeHR = 112 + Math.round(Math.random() * 10);
    setClockSync();
  }
  function clockNow() { return endedAt || Date.now(); }
  function setClockSync() {
    if (!state) return;
    var idx = state.sets.length - 1, now = clockNow();
    if (isMatchComplete(state) && !endedAt) {
      endedAt = Date.now(); now = endedAt;
      if (curSetIdx >= 0) setSeconds[curSetIdx] = (setSeconds[curSetIdx] || 0) + (now - curSetStartedAt) / 1000;
      curSetStartedAt = now;
      return;
    }
    if (curSetIdx === idx) return;
    if (curSetIdx >= 0 && idx > curSetIdx) setSeconds[curSetIdx] = (setSeconds[curSetIdx] || 0) + (now - curSetStartedAt) / 1000;
    curSetIdx = idx; curSetStartedAt = now;
  }
  function setElapsed(i) {
    var base = setSeconds[i] || 0;
    if (i === curSetIdx && !endedAt) base += (Date.now() - curSetStartedAt) / 1000;
    return base;
  }
  function matchElapsedSeconds() {
    return matchStartTime ? Math.max(0, Math.floor((clockNow() - matchStartTime) / 1000)) : 0;
  }
  function durationText(secs) {
    var m = Math.floor(secs / 60), sc = secs % 60, h = Math.floor(m / 60), rm = m % 60;
    return h > 0 ? h + " h " + rm + " m " + sc + " s" : m + " m " + sc + " s";
  }
  function calorieText() {
    var secs = matchElapsedSeconds();
    return (secs < 4 || !appSettings.health) ? "--" : String(Math.round(2 + secs * 0.13)) + "";
  }
  function footerText() {
    if (appMode) return '<span class="ft-ic">\uD83D\uDD25</span> ' + calorieText() + ' kcal <span class="ft-dot">\u00B7</span> <span class="ft-ic">\uD83D\uDD50</span> ' + durationText(matchElapsedSeconds());
    return FORMAT_LABELS[state.format] + matchTypeSuffix(state) + (isMatchComplete(state) ? "" : elapsedTimerText());
  }

  function tickFooter() {
    if (!state || isMatchComplete(state)) return;
    if (appMode) {
      // Heart rate drifts like a real wrist reading; points bump it (award()).
      fakeHR = Math.max(96, Math.min(172, fakeHR + (Math.random() * 4 - 2.1)));
      renderInfo();
      if (statsOpen && el.statsBody) {
        var live = el.statsBody.querySelector("[data-live-dur]");
        if (live) {
          var sc = setElapsed(Number(live.getAttribute("data-live-dur")));
          live.lastChild.textContent = Math.floor(sc / 60) + " m " + Math.floor(sc % 60) + " s";
        }
      }
    }
    if (!el.foot) return;
    el.foot[appMode ? "innerHTML" : "textContent"] = footerText();
  }

  // Plan §G: "🕐 mm:ss" -- deliberately simpler than the watch's "N m N s"/
  // "N h N m N s" (calories, also part of the watch footer, are impossible
  // in a browser and omitted per the plan's non-goals).
  function elapsedTimerText() {
    if (!matchStartTime) return "";
    var secs = Math.max(0, Math.floor((Date.now() - matchStartTime) / 1000));
    var m = Math.floor(secs / 60), s = secs % 60;
    return " · 🕐 " + (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s);
  }

  function award(player, remote) {
    if (scoringBlocked(remote)) return;

    // Resolve any still-pending deferred toast from the previous point's
    // sheet commit before this point's sheet can open — otherwise it could
    // fire mid-flight over this new, unrelated sheet (Gemini review on #49).
    if (deferredToastTimer) {
      clearTimeout(deferredToastTimer);
      deferredToastTimer = null;
      var flushEvents = deferredToastEvents;
      deferredToastEvents = null;
      if (flushEvents) applyEvents(flushEvents);
    }

    var prevState = state;
    history.push({ snapshot: clone(prevState), momentum: momentum.slice(), secondServe: isOnSecondServe, statsLen: stats.length });
    if (history.length > 200) history.shift();

    // `prevState` is the pre-reducer snapshot the pending point is built
    // from (plan §data model) — perpetualPoints never builds one (§C).
    var pending = prevState.cfg.disablesPointTracking ? null
      : window.DeuceMateTracking.buildPendingPoint(prevState, player, isOnSecondServe);

    var res = pointWon(prevState, player);
    state = res.state;
    if (isMatchComplete(state)) matchCompletionTime = Date.now();
    isOnSecondServe = false;
    fakeHR = Math.min(172, fakeHR + 1 + Math.random() * 4);
    momentum.push(player);
    if (momentum.length > 8) momentum.shift();
    flashPoint(player);

    if (pending && trackingEnabled) {
      // Open the categorisation sheet (plan §B). Toasts/changeover/banner
      // for this point are deferred until the sheet commits.
      pendingStat = pending;
      deferredEvents = res.events;
      sheetStep = 1;
      sheetOutcome = null;
      sheetShot = null;
      sheetBusy = false;
      render();
      return;
    }

    if (pending) {
      // Tracking off: silent uncategorized record, mirrors autoRecordPointStat.
      stats.push(window.DeuceMateTracking.buildUncategorizedStat(pending));
    }
    applyEvents(res.events);
    render();
  }

  function flashPoint(player) {
    var pts = player === "me" ? el.mePts : el.oppPts;
    if (!pts || pts.hidden) return;
    pts.classList.add("flash");
    setTimeout(function () { pts.classList.remove("flash"); }, 260);
  }

  // Shared by the main Undo button and the sheet's own "Undo point" button.
  function rollbackLastPoint() {
    if (!history.length) return false;
    var prev = history.pop();
    prev.snapshot.cfg = state.cfg;
    state = prev.snapshot;
    matchCompletionTime = null; endedAt = null;
    momentum = prev.momentum;
    isOnSecondServe = prev.secondServe;
    stats = stats.slice(0, prev.statsLen);
    return true;
  }

  function undo(remote) {
    remote = remote === true;
    // Blocked while a sheet is open (plan §UI state machine) — use the
    // sheet's own "Undo point" button instead. Also blocked while the stats
    // or changeover overlay is open (a left-swipe there should do nothing,
    // not undo a point the viewer can't currently see change / while
    // scoring input is meant to be fully blocked).
    if (!history.length || sheetStep || (!remote && statsOpen) || changeoverInfo || doublesDecisionPending()) return;
    rollbackLastPoint();
    if (deferredToastTimer) { clearTimeout(deferredToastTimer); deferredToastTimer = null; }
    deferredToastEvents = null;
    if (el.banner) el.banner.hidden = true;
    showToast("Undo");
    render();
  }

  // "Undo point" inside the sheet: rolls back the whole point (score +
  // pending categorisation) and closes the sheet. Disabled during the
  // 0.4s commit beat (plan §B).
  function undoPoint() {
    if (sheetBusy) return;
    if (sheetCommitTimer) { clearTimeout(sheetCommitTimer); sheetCommitTimer = null; }
    rollbackLastPoint();
    closeSheet();
    showToast("Undo");
    render();
  }

  function closeSheet() {
    pendingStat = null;
    sheetStep = null;
    sheetOutcome = null;
    sheetShot = null;
    sheetBusy = false;
    deferredEvents = null;
  }

  // Applying the selection (mirrors selectOutcome, ScoreViewModel ~L1165):
  // Double Fault commits immediately with endingShot "serve"; everything
  // else stashes the outcome and advances to step 2.
  function chooseOutcome(outcome, btns, index) {
    beginCommitBeat(btns, index, function () {
      if (outcome === "doubleFault") {
        commitSheetStat("doubleFault", "serve");
      } else {
        sheetOutcome = outcome;
        sheetStep = 2;
        render();
      }
    });
  }

  function knownPlayer(outcome, shot) {
    if (state.matchType !== "doubles") return null;
    return window.DeuceMateTracking.knownOutcomePlayer(pendingStat, outcome, shot, stats, !!state.cfg.noAdScoring);
  }

  function chooseEndingShot(shot, btns, index) {
    beginCommitBeat(btns, index, function () {
      if (state.matchType === "doubles" && !knownPlayer(sheetOutcome, shot)) {
        sheetShot = shot;
        sheetStep = 3;
        render();
      } else {
        commitSheetStat(sheetOutcome, shot);
      }
    });
  }

  function sheetBack() {
    if (sheetBusy) return;
    if (sheetStep === 3) {
      sheetShot = null;
      sheetStep = 2;
    } else {
      sheetOutcome = null;
      sheetStep = 1;
    }
    render();
  }

  // Commit beat (plan §B): chosen button gets a check badge, siblings dim to
  // 35% opacity, further taps are ignored, then after 0.4s `onApply` runs.
  // Mutates the live sheet DOM directly rather than going through render() —
  // a full re-render would rebuild the button list from state and lose this
  // transient visual (sheetStep/sheetOutcome haven't changed yet).
  function beginCommitBeat(btns, chosenIndex, onApply) {
    if (sheetBusy) return;
    sheetBusy = true;
    btns.forEach(function (b, i) {
      b.disabled = true;
      if (i === chosenIndex) {
        var check = document.createElement("span");
        check.className = "check";
        check.textContent = "✓";
        b.appendChild(check);
      } else {
        b.classList.add("dimmed");
      }
    });
    if (el.sheetUndo) el.sheetUndo.disabled = true;
    sheetCommitTimer = setTimeout(function () {
      sheetCommitTimer = null;
      sheetBusy = false;
      onApply();
    }, 400);
  }

  function commitSheetStat(outcome, endingShot, player) {
    var tracking = window.DeuceMateTracking;
    var point = tracking.buildPointStat(pendingStat, outcome, endingShot);
    player = player || knownPlayer(outcome, endingShot);
    if (tracking.attributionChoices(point, outcome).includes(player)) point.doublesOutcomePlayer = player;
    stats.push(point);
    var events = deferredEvents;
    closeSheet();
    render();
    // Toasts/changeovers queued during categorisation appear 0.4s past
    // commit (mirrors commitPointStat's DispatchQueue delay, ScoreViewModel
    // ~L1231). Stashed in deferredToastEvents (not the `events` closure
    // alone) so award() can flush it early if another point is scored
    // before this timer fires.
    deferredToastEvents = events;
    deferredToastTimer = setTimeout(function () {
      deferredToastTimer = null;
      var e = deferredToastEvents;
      deferredToastEvents = null;
      applyEvents(e);
    }, 400);
  }

  var STEP2_QUESTIONS = {
    winner: "Winning shot?",
    forcedError: "Shot that forced it?",
    unforcedError: "Shot of the error?"
  };
  // Outcome tints as r,g,b (MatchStats.swift ~L34-37) — step 2's header uses
  // these at 30% opacity (plan §B).
  var OUTCOME_TINT_RGB = {
    winner: "77,199,128",
    forcedError: "235,179,77",
    unforcedError: "168,128,235"
  };

  function shotLabel(outcome, shot) {
    if (shot === "serve") return outcome === "winner" ? "Ace" : "Serve";
    return window.DeuceMateTracking.ENDING_SHOT_LABELS[shot];
  }

  // Two-per-row grid; a trailing odd item spans the full width (plan §B).
  function buildSheetButtonsGrid(items, renderBtn) {
    var grid = document.createElement("div");
    grid.className = "sheet-buttons";
    var btns = items.map(function (item, i) {
      var b = document.createElement("button");
      b.type = "button";
      renderBtn(b, item, i);
      if (i === items.length - 1 && items.length % 2 === 1) b.classList.add("full");
      grid.appendChild(b);
      return b;
    });
    el.sheet.appendChild(grid);
    return btns;
  }

  function buildSheetUndo() {
    var btn = document.createElement("button");
    btn.type = "button";
    btn.className = "sheet-undo";
    btn.textContent = "↶ Undo point";
    btn.addEventListener("click", undoPoint);
    el.sheet.appendChild(btn);
    return btn;
  }

  function buildSheetStep1() {
    var pending = pendingStat;
    var won = pending.winner === "me";
    var yourServe = pending.server === "me";

    var header = document.createElement("div");
    header.className = "sheet-header";
    header.style.background = won ? "#21472E" : "#52242E";
    var title = document.createElement("div");
    title.className = "sheet-title";
    var server = window.DeuceMateTracking.DOUBLES_PLAYERS[pending.doublesServer];
    title.textContent = (won ? "Won" : "Lost") + " — " + (server ? server + " serving" : (yourServe ? "Your" : "Their") + " serve");
    if (pending.isSecondServe) {
      var cap = document.createElement("span");
      cap.className = "sheet-2nd";
      cap.textContent = "2nd";
      title.appendChild(cap);
    }
    header.appendChild(title);
    el.sheet.appendChild(header);

    // PointOutcome.userSelectable order (PointStat.swift L24-26); Double
    // Fault only shows on a lost second-serve point (PointCategorySheet ~L51-57).
    var outcomes = window.DeuceMateTracking.USER_SELECTABLE_OUTCOMES.filter(function (o) {
      return o !== "doubleFault" || window.DeuceMateTracking.doubleFaultAvailable(pending);
    });
    var btns = buildSheetButtonsGrid(outcomes, function (b, outcome) {
      b.className = "sheet-btn sheet-outcome-" + outcome;
      b.textContent = window.DeuceMateTracking.OUTCOME_LABELS[outcome];
    });
    outcomes.forEach(function (outcome, i) {
      btns[i].addEventListener("click", function () { chooseOutcome(outcome, btns, i); });
    });

    el.sheetUndo = buildSheetUndo();
  }

  function buildSheetStep2() {
    var pending = pendingStat, outcome = sheetOutcome;

    var header = document.createElement("div");
    header.className = "sheet-header";
    header.style.background = "rgba(" + OUTCOME_TINT_RGB[outcome] + ",.3)";

    var back = document.createElement("button");
    back.type = "button";
    back.className = "sheet-back";
    back.textContent = "‹";
    back.setAttribute("aria-label", "Back");
    back.addEventListener("click", sheetBack);
    header.appendChild(back);

    var title = document.createElement("div");
    title.className = "sheet-title";
    title.textContent = window.DeuceMateTracking.OUTCOME_LABELS[outcome];
    var sub = document.createElement("span");
    sub.className = "sub";
    sub.textContent = STEP2_QUESTIONS[outcome];
    title.appendChild(sub);
    header.appendChild(title);
    el.sheet.appendChild(header);

    var shots = window.DeuceMateTracking.endingShotOptions(outcome, pending);
    var btns = buildSheetButtonsGrid(shots, function (b, shot) {
      b.className = "sheet-btn sheet-shot";
      b.textContent = shotLabel(outcome, shot);
    });
    shots.forEach(function (shot, i) {
      btns[i].addEventListener("click", function () { chooseEndingShot(shot, btns, i); });
    });

    el.sheetUndo = buildSheetUndo();
  }

  function buildPlayerStep() {
    var tracking = window.DeuceMateTracking;
    var header = document.createElement("div");
    header.className = "sheet-header";
    var back = document.createElement("button");
    back.type = "button";
    back.className = "sheet-back";
    back.textContent = "‹";
    back.setAttribute("aria-label", "Back");
    back.addEventListener("click", sheetBack);
    var title = document.createElement("div");
    title.className = "sheet-title";
    title.textContent = sheetOutcome === "winner" ? "Who hit the winner?" : "Who made the error?";
    header.append(back, title);
    el.sheet.appendChild(header);

    var players = tracking.attributionChoices(pendingStat, sheetOutcome).concat([null]);
    var buttons = buildSheetButtonsGrid(players, function (button, player) {
      button.className = "sheet-btn sheet-shot";
      button.textContent = tracking.DOUBLES_PLAYERS[player] || "Skip player";
    });
    players.forEach(function (player, index) {
      buttons[index].addEventListener("click", function () { commitSheetStat(sheetOutcome, sheetShot, player); });
    });
    el.sheetUndo = buildSheetUndo();
  }

  function renderSheet() {
    if (!el.sheet) return;
    if (!sheetStep) { el.sheet.hidden = true; el.sheet.innerHTML = ""; return; }
    el.sheet.hidden = false;
    el.sheet.innerHTML = "";
    if (sheetStep === 1) buildSheetStep1();
    else if (sheetStep === 2) buildSheetStep2();
    else buildPlayerStep();
  }

  /* ====================================================================
     Live stats overlay (plan §D, mirrors MatchStatsView.swift +
     MatchStatsSummary.swift via window.DeuceMateTracking.matchStatsSummary).
     ==================================================================== */

  // Mirrors ScoreViewModel's statsTrackingEnabled: folds the setup toggle
  // together with the format's disablesPointTracking flag, since the setup
  // toggle itself has no format-awareness — without this, Perpetual Points
  // would show the misleading "No tracked points yet." instead of "tracking
  // was off for this match."
  function statsTrackingEnabled() {
    return !!state && trackingEnabled && !state.cfg.disablesPointTracking;
  }
  function canOpenStats() {
    return !!state && !shellOpen() && !sheetStep && !changeoverInfo && !doublesDecisionPending();
  }
  function openStats() {
    if (!canOpenStats()) return;
    statsOpen = true;
    statsSetFilter = null;
    render();
  }
  function closeStats() {
    statsOpen = false;
    // "View stats" (§E) hides the completion banner to open the overlay --
    // restore it on close so the match-complete panel (and its Play again
    // button) isn't gone for good; a mid-match close has nothing to restore
    // (the banner was never shown), so this only fires post-match.
    if (state && isMatchComplete(state) && el.banner) el.banner.hidden = false;
    render();
  }
  function toggleStatsButton() {
    if (statsOpen) { closeStats(); return; }
    openStats();
  }
  function toggleStatsGesture() {
    if (statsOpen) { closeStats(); return; }
    if (!statsTrackingEnabled()) return;
    openStats();
  }

  function statsFilteredPoints() {
    if (statsSetFilter === null) return stats;
    return stats.filter(function (s) { return s.setIndex === statsSetFilter; });
  }

  function buildStatsSetFilter() {
    if (!el.statsSetFilter) return;
    el.statsSetFilter.innerHTML = "";
    var count = state.sets.length;
    // MatchStatsView: filters = [.all] + one per set, so even a single set shows "All | S1" while tracking is on.
    el.statsSetFilter.hidden = appMode ? !statsTrackingEnabled() : count <= 1;
    if (el.statsSetFilter.hidden) return;
    // Defensive clamp: statsSetFilter can only reference an out-of-range set
    // if state.sets shrank while the overlay was open, which can't currently
    // happen (scoring/undo are blocked while statsOpen) — kept for safety.
    if (statsSetFilter !== null && statsSetFilter >= count) statsSetFilter = null;
    var options = [null];
    for (var i = 0; i < count; i++) options.push(i);
    options.forEach(function (i) {
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "stats-setbtn";
      var isActive = statsSetFilter === i;
      btn.setAttribute("aria-pressed", isActive ? "true" : "false");
      btn.textContent = i === null ? "All" : (isDecidingSuperTiebreak(state.cfg, i) ? "TB" : "S" + (i + 1));
      btn.addEventListener("click", function () { statsSetFilter = i; render(); });
      el.statsSetFilter.appendChild(btn);
    });
  }

  function statsRowEl(label, value) {
    var r = document.createElement("div");
    r.className = "stats-kv";
    var a = document.createElement("span"); a.textContent = label;
    var b = document.createElement("span"); b.className = "v"; b.textContent = value;
    r.appendChild(a); r.appendChild(b);
    return r;
  }
  function buildLiveDurations() {
    var idxs = statsSetFilter === null ? state.sets.map(function (_, i) { return i; }) : [statsSetFilter];
    var wrap = document.createElement("div");
    wrap.className = "stats-durations";
    // setDurationSection: only when the chosen sets have tracked points or a recorded (finished) duration
    var hasData = idxs.some(function (i) {
      return stats.some(function (p) { return p.setIndex === i; }) || i < state.sets.length - 1 || isMatchComplete(state);
    });
    if (!hasData) return wrap;
    idxs.forEach(function (i) {
      var label = (idxs.length > 1 ? (isDecidingSuperTiebreak(state.cfg, i) ? "TB" : "S" + (i + 1)) + " " : "") + "Duration";
      var secs = setElapsed(i);
      var finished = i < state.sets.length - 1 || isMatchComplete(state);
      var row = statsRowEl(label, finished ? Math.floor(secs / 60) + " m" : Math.floor(secs / 60) + " m " + Math.floor(secs % 60) + " s");
      if (!finished) row.setAttribute("data-live-dur", String(i));
      wrap.appendChild(row);
    });
    wrap.appendChild(statsDivider());
    return wrap;
  }

  function buildStatsBody() {
    if (!el.statsBody) return;
    el.statsBody.innerHTML = "";
    if (appMode) el.statsBody.appendChild(buildLiveDurations());
    if (!statsTrackingEnabled()) {
      el.statsBody.appendChild(statsEmptyEl("Point outcome tracking was off for this match."));
      return;
    }
    var filtered = statsFilteredPoints();
    if (!filtered.length) {
      el.statsBody.appendChild(statsEmptyEl("No tracked points yet."));
      return;
    }
    buildStatsContent(el.statsBody, filtered, state.matchType);
  }

  function renderStats() {
    if (!el.stats) return;
    el.stats.hidden = !statsOpen;
    if (!statsOpen) return;
    if (el.statsTitle) el.statsTitle.textContent = isMatchComplete(state) ? "Match Stats" : "Live Stats";
    if (el.statsFormat) el.statsFormat.textContent = FORMAT_LABELS[state.format] + matchTypeSuffix(state);
    buildStatsSetFilter();
    buildStatsBody();
  }

  // Mirrors ContentView's match-complete panel (plan §E): "You Won! 🏆" green
  // / "Opponent Won" white85%, "Match Complete" subtitle, a "📊 View stats"
  // affordance gated on tracking having actually produced stats (mirrors
  // `hasStats = statsTrackingEnabled && !currentMatchStats.isEmpty`).
  // Any changeover tied to the match-ending point itself is intentionally
  // dropped (matches the demo's prior behavior and real tennis semantics —
  // there's nothing left to change ends for once the match is over).
  function applyEvents(events) {
    var winner = matchWinner(state);
    var matchEvt = events.filter(function (e) { return e.t === "matchWon"; })[0];
    if (matchEvt || (winner && isMatchComplete(state))) {
      var w = matchEvt ? matchEvt.winner : winner;
      var iWon = w === "me";
      if (el.bannerTitle) {
        el.bannerTitle.textContent = iWon ? "You Won! 🏆" : "Opponent Won";
        el.bannerTitle.classList.toggle("win", iWon);
        el.bannerTitle.classList.toggle("loss", !iWon);
      }
      var hasStats = statsTrackingEnabled() && stats.length > 0;
      if (el.viewStats) el.viewStats.hidden = !hasStats;
      if (el.banner) el.banner.hidden = false; else if (!appMode) showToast(iWon ? "You win! 🎾" : "Opponent wins");
      render();
      return;
    }
    var setEvt = events.filter(function (e) { return e.t === "setWon"; })[0];
    var game = events.filter(function (e) { return e.t === "gameWon"; })[0];
    var change = events.filter(function (e) { return e.t === "changeover"; })[0];

    // "Who serves next?" (plan §Phase 6) takes priority over any changeover
    // tied to this same boundary -- drop the changeover (matches the
    // match-end changeover already being dropped above) and show the
    // doubles overlay instead. Not gated on the `game` event: tiebreak-only
    // formats (superTiebreak, perpetualSuperTiebreak, perpetualPoints) never
    // emit one, so doublesDecisionPending() itself (which already accounts
    // for that case) is the only correct condition here. render() is called
    // explicitly since this can run from the 0.4s deferred-sheet-commit
    // timer, which has no other render() in its own call chain.
    if (doublesDecisionPending()) { render(); return; }

    // Game/set-won toasts are a demo-only aid the watch doesn't have (plan
    // §F) -- kept as transient toasts. A changeover, if any, opens the
    // blocking overlay; the two can coexist (e.g. a set-won toast alongside
    // the tiebreak-begins overlay that immediately follows it).
    if (setEvt) showToast(setEvt.winner === "me" ? "Set — you" : "Set — opponent");
    else if (game) showToast(game.winner === "me" ? "Game — you" : "Game — opponent");
    else showToast(null);
    if (change) openChangeover(change);
  }

  function showToast(text) {
    if (appMode) return; // the real watch has no game/set/undo toasts
    if (toastTimer) { clearTimeout(toastTimer); toastTimer = null; }
    if (!el.toast) return;
    if (!text) { el.toast.hidden = true; el.toast.textContent = ""; return; }
    el.toast.textContent = text;
    el.toast.hidden = false;
    toastTimer = setTimeout(function () { if (el.toast) el.toast.hidden = true; }, 1900);
  }

  // ---- Changeover overlay (plan §F, mirrors ChangeoverAckOverlay) ----
  function openChangeover(change) {
    changeoverInfo = { symbol: change.symbol, reason: changeoverReasonText(change) };
    render();
  }
  function ackChangeover() {
    changeoverInfo = null;
    render();
  }
  function renderChangeover() {
    if (!el.changeover) return;
    el.changeover.hidden = !changeoverInfo;
    if (!changeoverInfo) return;
    if (el.changeoverSymbol) el.changeoverSymbol.textContent = changeoverInfo.symbol;
    if (el.changeoverReason) el.changeoverReason.textContent = changeoverInfo.reason;
  }

  function render() {
    // Guards the setup-card toggle, which can call render() before any
    // match has started (state is only set by startMatch()).
    if (!state) return;
    var cfg = state.cfg;

    // Server: a tennis ball on the serving row, a faint circle otherwise.
    // A yellow "2" badge overlays the ball while isOnSecondServe is set
    // (plan §A, mirrors ContentView.serverIndicator ~L470-479). In doubles,
    // the serving team's ball also carries a small black capsule naming the
    // individual server (plan §Phase 6, mirrors DoublesServer.displayName).
    var isDoubles = state.matchType === "doubles";
    var meName = el.meRow && el.meRow.querySelector(".w-name");
    if (meName) meName.textContent = window.DeuceMateTracking.sideLabel(state.matchType, "me");
    setServerIcon(el.meServer, state.currentServer === "me", state.currentServer === "me" && isOnSecondServe,
      isDoubles && state.currentServer === "me" ? DOUBLES_DISPLAY_NAME[state.doublesServer] : null);
    setServerIcon(el.oppServer, state.currentServer === "opponent", state.currentServer === "opponent" && isOnSecondServe,
      isDoubles && state.currentServer === "opponent" ? DOUBLES_DISPLAY_NAME[state.doublesServer] : null);

    // Per-player score cells (completed sets neutral, current set highlighted).
    buildCells(el.meCells, state, "me");
    buildCells(el.oppCells, state, "opponent");

    // Compact current-game point badge — hidden for tiebreak-only formats and
    // once the match is complete, exactly like the watch.
    var showBadge = !isMatchComplete(state) && cfg.playRegularSets;
    if (el.mePts) el.mePts.hidden = !showBadge;
    if (el.oppPts) el.oppPts.hidden = !showBadge;
    if (showBadge) {
      if (el.mePts) el.mePts.textContent = watchPointLabel(state, "me");
      if (el.oppPts) el.oppPts.textContent = watchPointLabel(state, "opponent");
    }

    // Momentum strip (last 8 points, oldest first) — hidden once the match
    // completes (plan §G, mirrors ContentView ~L171: the whole slot is
    // omitted, not just dimmed).
    if (el.momentum) {
      el.momentum.hidden = isMatchComplete(state);
      if (!el.momentum.hidden) {
        el.momentum.innerHTML = "";
        for (var i = 0; i < 8; i++) {
          var pip = document.createElement("span");
          pip.className = "w-pip";
          var idx = momentum.length - 8 + i;
          if (idx >= 0) pip.classList.add(momentum[idx] === "me" ? "me" : "opp");
          el.momentum.appendChild(pip);
        }
      }
    }

    if (appMode) setClockSync();
    if (el.foot) {
      el.foot[appMode ? "innerHTML" : "textContent"] = footerText();
      el.foot.hidden = appMode && isMatchComplete(state);
    }
    if (appMode) renderApp();

    // First-game gesture hint (plan §G, mirrors ContentView's
    // hasCompletedFirstGame): visible until the first game completes or the
    // match ends (covers tiebreak-only formats where gameCount never moves),
    // then stays gone for the rest of the match.
    if (!hasCompletedFirstGame && (state.gameCount > 0 || isMatchComplete(state))) hasCompletedFirstGame = true;
    if (el.firstGameHint) el.firstGameHint.hidden = hasCompletedFirstGame;

    renderSheet();
    renderStats();
    renderChangeover();
    if (el.doublesDecision) el.doublesDecision.hidden = !doublesDecisionPending();

    // All scoring input is blocked while the categorisation sheet, the stats
    // overlay, the changeover overlay, or the doubles decision is open (plan
    // §UI state machine) — "New match" is the one exception (unguarded).
    // The stats toggle itself stays enabled while open so it can still close
    // the overlay.
    var over = isMatchComplete(state);
    var blocked = shellOpen() || !!sheetStep || statsOpen || !!changeoverInfo || doublesDecisionPending();
    if (el.undo) el.undo.disabled = !history.length || blocked;
    if (el.ptMe) el.ptMe.disabled = over || blocked;
    if (el.ptOpp) el.ptOpp.disabled = over || blocked;
    if (el.secondServe) {
      el.secondServe.disabled = !canToggleSecondServe();
      el.secondServe.classList.toggle("active", isOnSecondServe);
    }
    if (el.statsToggle) el.statsToggle.disabled = !canOpenStats();
    if (api.hooks.change) api.hooks.change();
  }

  /* ---- ContentView's lower half (appMode): momentum / ends-switch reminder,
     CourtSideView + Heart-rate + Compass badges, and the match-complete
     panel. Heart rate and calories are invented — a browser has no HealthKit. */
  var courtBuilt = false, courtDots = null;
  var courtInitialHeading = 205, fakeHeading = 205;
  function isAtGameStart() {
    if (isMatchComplete(state)) return false;
    var last = lastSet(state);
    if (last && last.isTieBreak) return state.pointCountInTiebreak % 6 === 0;
    return state.currentPointsMe === 0 && state.currentPointsOpponent === 0;
  }
  function currentCourtBearing() {
    if (state.cfg.fixedDeuceSide) return courtInitialHeading;
    var last = lastSet(state), tb = last && last.isTieBreak;
    var changeovers = Math.floor((state.gameCount + 1) / 2) + (tb ? Math.floor(state.pointCountInTiebreak / 6) : 0);
    return (courtInitialHeading + (changeovers % 2 === 1 ? 180 : 0)) % 360;
  }
  function renderCourt() {
    if (!el.court) return;
    if (!courtBuilt) {
      el.court.innerHTML = "";
      courtDots = [];
      for (var r = 0; r < 2; r++) {
        if (r === 1) { var line = document.createElement("div"); line.className = "cs-line"; el.court.appendChild(line); }
        var row = document.createElement("div"); row.className = "cs-row";
        var dot = document.createElement("span"); dot.className = "cs-dot";
        row.appendChild(dot); el.court.appendChild(row); courtDots.push(dot);
      }
      courtBuilt = true;
    }
    var server = state.currentServer, deuce = isDeuceSide(state);
    var serverOnLeft = !server ? false : (server === "me" ? !deuce : deuce);
    el.court.setAttribute("data-server", server || "none");
    // top = opponent, bottom = me (CourtSideView draws the opponent on top)
    [["opponent", courtDots[0]], ["me", courtDots[1]]].forEach(function (p) {
      var isServer = server === p[0], isReceiver = !isServer && !!server;
      var left = isServer ? serverOnLeft : !serverOnLeft;
      p[1].style.left = state.cfg.fixedDeuceSide ? "calc(20 * var(--pt))" : (left ? "calc(7 * var(--pt))" : "calc(33 * var(--pt))");
      p[1].className = "cs-dot" + (isServer ? " server" : isReceiver ? " receiver" : "");
    });
  }
  function renderHR() {
    if (!el.hr) return;
    if (!appSettings.health) {
      el.hr.className = "w-hr band-none";
      var nv = el.hr.querySelector("[data-hr-val]"); if (nv) nv.textContent = "--";
      return;
    }
    var bpm = Math.round(fakeHR);
    var band = bpm >= 170 ? "max" : bpm >= 150 ? "high" : bpm >= 120 ? "mod" : "low";
    el.hr.className = "w-hr band-" + band;
    var v = el.hr.querySelector("[data-hr-val]");
    if (v) v.textContent = String(bpm);
  }
  var CARDINALS = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
  function renderCompass() {
    if (!el.compass) return;
    var show = appSettings.compass && !state.cfg.fixedDeuceSide && isAtGameStart();
    el.compass.hidden = !show;
    if (!show) return;
    var bearing = currentCourtBearing();
    // The wrist turns to the new end over a few seconds after a changeover.
    var diffToTarget = ((bearing - fakeHeading + 540) % 360) - 180;
    fakeHeading = (fakeHeading + Math.max(-70, Math.min(70, diffToTarget)) + 360) % 360;
    var live = (fakeHeading + Math.sin(Date.now() / 900) * 4 + 360) % 360;
    var delta = ((bearing - live + 540) % 360) - 180;
    var dist = Math.min(Math.abs(live - bearing), 360 - Math.abs(live - bearing));
    el.compass.className = "w-compass " + (dist <= 45 ? "ok" : dist >= 135 ? "bad" : "mid");
    var arrow = el.compass.querySelector("[data-compass-arrow]");
    if (arrow) arrow.style.transform = "rotate(" + delta.toFixed(0) + "deg)";
    var lab = el.compass.querySelector("[data-compass-label]");
    if (lab) lab.textContent = CARDINALS[Math.floor((bearing + 22.5) / 45) % 8];
  }
  function renderInfo() {
    if (!appMode || !state || !el.info) return;
    renderCourt(); renderHR(); renderCompass();
  }
  function renderApp() {
    var over = isMatchComplete(state);
    var rem = state.cfg.fixedDeuceSide ? null : nextSetRequiresEndsSwitch(state);
    var recSide = rem === null && receiverChoosesServiceSide(state);
    var showBanner = !over && (rem !== null || recSide);
    if (el.reminder) {
      el.reminder.hidden = !showBanner;
      if (rem !== null) {
        el.reminder.className = "w-reminder " + (rem ? "players" : "balls");
        el.reminder.textContent = (rem ? "\uD83D\uDD01 \uD83D\uDC65  Players change ends" : "\uD83D\uDD01 \uD83C\uDFBE  Balls change ends");
      } else if (recSide) {
        el.reminder.className = "w-reminder balls";
        el.reminder.textContent = "\uD83C\uDFBE  Receiver chooses side";
      }
    }
    if (el.momentum) el.momentum.hidden = over || showBanner;
    if (el.info) el.info.hidden = over;
    renderInfo();
    if (el.complete) {
      el.complete.hidden = !over;
      if (over) {
        var iWon = matchWinner(state) === "me";
        if (el.completeTitle) {
          el.completeTitle.textContent = iWon ? "You Won! \uD83C\uDFC6" : "Opponent Won";
          el.completeTitle.className = "w-complete-title " + (iWon ? "win" : "loss");
        }
        var cc = el.complete.querySelector(".w-complete-card");
        if (cc) cc.className = "w-complete-card" + (iWon ? " win" : "");
        if (el.completeStats) el.completeStats.hidden = !(statsTrackingEnabled() && stats.length > 0);
      }
    }
  }

  /* ---- Driver API for the app shell (watch-demo-app.js) ------------------
     The shell owns every screen around the scoreboard (home, setup, settings,
     history, guide, warm-up, server pick); this closure stays the one live
     match, exactly like ScoreViewModel behind the watch's views. ---- */
  var api = root.__deuceMateApi = { hooks: {} };
  function resetOverlays() {
    statsOpen = false; statsSetFilter = null; pendingStat = null; sheetStep = null; sheetOutcome = null; sheetShot = null;
    sheetBusy = false; deferredEvents = null; changeoverInfo = null;
    if (sheetCommitTimer) { clearTimeout(sheetCommitTimer); sheetCommitTimer = null; }
    if (deferredToastTimer) { clearTimeout(deferredToastTimer); deferredToastTimer = null; }
    deferredToastEvents = null;
  }
  api.configure = function (o) {
    if (o.tracking != null) trackingEnabled = !!o.tracking;
    if (o.compass != null) { appSettings.compass = !!o.compass; if (state) renderInfo(); }
    if (o.health != null) { appSettings.health = !!o.health; if (state) renderInfo(); }
  };
  api.start = function (cfg) {
    chosenMatchType = cfg.matchType === "doubles" ? "doubles" : "singles";
    chosenFormat = cfg.format;
    chosenServer = cfg.server || "me";
    chosenDoublesServer = cfg.doublesServer || "me";
    api.configure(cfg);
    courtInitialHeading = fakeHeading = 205;
    startMatch();
  };
  api.loadScenario = function (cfg, points) {
    api.start(cfg);
    var seq = points || [];
    for (var i = 0; i < seq.length; i++) {
      var winner = seq[i];
      if (cfg.undoSeededPoints !== false) {
        history.push({ snapshot: clone(state), momentum: momentum.slice(), secondServe: false, statsLen: stats.length });
        if (history.length > 200) history.shift();
      }
      if (!state.cfg.disablesPointTracking && window.DeuceMateTracking) {
        var pending = window.DeuceMateTracking.buildPendingPoint(state, winner, false);
        stats.push(window.DeuceMateTracking.buildUncategorizedStat(pending));
      }
      var res = pointWon(state, winner);
      state = res.state;
      momentum.push(winner);
      if (momentum.length > 8) momentum.shift();
    }
    resetOverlays();
    showToast(null);
    hasCompletedFirstGame = state.gameCount > 0;
    var seededOffsetMs = (18 + seq.length * 28) * 1000;
    matchStartTime = Date.now() - seededOffsetMs;
    recordStart = matchStartTime;
    curSetStartedAt = matchStartTime;
    fakeHR = 118 + Math.min(34, Math.round(seq.length * 0.9));
    setClockSync();
    render();
  };
  api.active = function () { return !!state; };
  api.complete = function () { return !!state && isMatchComplete(state); };
  api.hasProgress = function () {
    if (!state) return false;
    return resumeEvents.length > 0 || stats.length > 0 || history.length > 0 || state.currentPointsMe > 0 || state.currentPointsOpponent > 0 ||
      state.sets.some(function (x) { return x.gamesMe > 0 || x.gamesOpponent > 0 || x.tieBreakPointsMe > 0 || x.tieBreakPointsOpponent > 0; });
  };
  api.modalKind = function () { return statsOpen ? "stats" : api.modalOpen() ? "other" : null; };
  api.closeStats = function () { if (statsOpen) closeStats(); };
  api.modalOpen = function () { return !!sheetStep || statsOpen || !!changeoverInfo || (!!state && doublesDecisionPending()); };
  api.refresh = function () { if (state) render(); };
  api.clear = function () {
    state = null; history = []; momentum = []; stats = []; isOnSecondServe = false;
    resetOverlays();
    if (footerTimer) { clearInterval(footerTimer); footerTimer = null; }
    matchStartTime = null; matchCompletionTime = null; hasCompletedFirstGame = false;
    resumeEvents = []; priorFakeActivity = {steps:0,kcal:0,elapsed:0,points:0};
  };
  // A MatchRecord-shaped snapshot. Durations are floored at ~24 s a point so a
  // hurried demo still saves a believable match; steps/calories are invented.
  api.snapshot = function (endAtCurrentScore) {
    if (!state) return null;
    var complete = isMatchComplete(state) || !!endAtCurrentScore;
    var winner = complete ? leaderWhenStopped(state) : null;
    var played = Math.max(history.length, stats.length);
    var elapsed = Math.max(matchElapsedSeconds(), played * 24);
    var perSet = {}, tot = 0;
    state.sets.forEach(function (_, i) { perSet[i] = Math.round(setElapsed(i)); tot += perSet[i]; });
    var scale = tot > 0 ? elapsed / tot : 1;
    Object.keys(perSet).forEach(function (k) { perSet[k] = Math.max(60, Math.round(perSet[k] * scale)); });
    var mins = Math.max(0, elapsed - priorFakeActivity.elapsed) / 60, newPlayed=Math.max(0,played-priorFakeActivity.points);
    return {
      id: "m" + Date.now() + Math.floor(Math.random() * 1000),
      startTime: recordStart || matchStartTime || Date.now(), endTime: complete ? (matchCompletionTime || Date.now()) : null,
      resumeEvents: sessions.merge([],resumeEvents), parkedAt: null,
      iWon: complete ? (winner ? winner === "me" : null) : null,
      format: state.format, matchType: state.matchType,
      sets: clone(state).sets, currentPointsMe: state.currentPointsMe, currentPointsOpponent: state.currentPointsOpponent,
      stats: stats.map(function (p) { return Object.assign({}, p); }),
      trackingOn: trackingEnabled && !state.cfg.disablesPointTracking,
      elapsed: Math.round(elapsed), setElapsed: perSet,
      steps: priorFakeActivity.steps + (appSettings.health ? Math.round(mins * 36 + newPlayed * 4) : 0), kcal: priorFakeActivity.kcal + (appSettings.health ? Math.round(mins * 7.6 + newPlayed * 0.4) : 0),
      pointsPlayed: played,
      resume: { completionTime: matchCompletionTime, state: clone(state), momentum: momentum.slice(), secondServe: isOnSecondServe, trackingEnabled: trackingEnabled,
        pending: pendingStat ? Object.assign({}, pendingStat) : null, pendingOutcome: sheetOutcome, pendingShot: sheetShot,
        pendingEvents: deferredEvents ? deferredEvents.slice() : null,
        pendingUndo: pendingStat && history.length ? JSON.parse(JSON.stringify(history[history.length - 1])) : null }
    };
  };
  api.restore = function (rec) {
    state = clone(rec.resume.state);
    state.cfg = cfgFor(rec.format);
    history = []; momentum = rec.resume.momentum.slice(); isOnSecondServe = !!rec.resume.secondServe;
    stats = rec.stats.map(function (p) { return Object.assign({}, p); });
    trackingEnabled = rec.resume.trackingEnabled;
    resetOverlays();
    if (rec.resume.pending) {
      pendingStat = Object.assign({}, rec.resume.pending);
      sheetOutcome = rec.resume.pendingOutcome || null;
      sheetShot = rec.resume.pendingShot || null;
      sheetStep = sheetShot ? 3 : sheetOutcome ? 2 : 1;
      deferredEvents = rec.resume.pendingEvents || [];
      if (rec.resume.pendingUndo) history.push(JSON.parse(JSON.stringify(rec.resume.pendingUndo)));
    }
    hasCompletedFirstGame = state.gameCount > 0;
    matchStartTime = Date.now() - rec.elapsed * 1000;
    recordStart = rec.startTime;
    resumeEvents = sessions.merge([], rec.resumeEvents);
    priorFakeActivity = {steps:Number(rec.steps||0),kcal:Number(rec.kcal||0),elapsed:Number(rec.elapsed||0),points:Number(rec.pointsPlayed||(rec.stats||[]).length)};
    matchCompletionTime = rec.resume.completionTime || null;
    resetClocks();
    Object.keys(rec.setElapsed || {}).forEach(function (k) { setSeconds[k] = rec.setElapsed[k]; });
    if (footerTimer) clearInterval(footerTimer);
    footerTimer = setInterval(tickFooter, 1000);
    render();
  };
  api.stateRef = function () { return state; };

  // The browser iPhone sends commands to this same scorer, just like
  // PhoneMatchSyncService. Never create a second scoring state on the phone.
  api.phoneState = function () {
    return {
      pending: pendingStat ? Object.assign({}, pendingStat) : null,
      outcome: sheetOutcome, choosingPlayer: sheetStep === 3, busy: sheetBusy,
      changeover: changeoverInfo, doublesDecision: !!state && doublesDecisionPending(),
      canScore: !scoringBlocked(true), canUndo: history.length > 0 && !sheetStep && !changeoverInfo && !doublesDecisionPending(),
      canSecondServe: canToggleSecondServe()
    };
  };
  api.phoneCommand = function (command, value, matchID) {
    if (!api.hooks.phoneInputEnabled || !api.hooks.phoneInputEnabled() || !state) return false;
    if (!matchID || !api.hooks.phoneMatchID || matchID !== api.hooks.phoneMatchID()) return false;
    if (command === "point" && (value === "me" || value === "opponent")) {
      // The watch rejects a score command while it is categorizing, mid-changeover or complete (scoringBlocked).
      if (scoringBlocked(true)) return false;
      award(value, true);
    }
    else if (command === "undo") { if (pendingStat) undoPoint(); else undo(true); }
    else if (command === "secondServe") toggleSecondServe(true);
    // Mirrors the native prompt answers (LiveWatchPrompt): the same functions
    // as the Watch overlay's own buttons, so both screens clear together.
    // "Who serves next?" is answered before a changeover, as on the Watch.
    else if (command === "acknowledgeChangeover") {
      if (!changeoverInfo || doublesDecisionPending() || pendingStat) return false;
      ackChangeover();
    } else if (command === "doublesServer") {
      if (!doublesDecisionPending() || pendingStat || (value !== "me" && value !== "partner")) return false;
      resolveDoublesTeamServer(state, value);
      render();
    }
    else if (command === "back" && pendingStat && sheetStep > 1) sheetBack();
    else if (command === "outcome" && pendingStat && sheetStep === 1 && !sheetBusy) {
      var T = window.DeuceMateTracking;
      if (T.USER_SELECTABLE_OUTCOMES.indexOf(value) < 0 ||
          (value === "doubleFault" && !T.doubleFaultAvailable(pendingStat))) return;
      chooseOutcome(value, [], -1);
    } else if (command === "shot" && pendingStat && sheetStep === 2 && !sheetBusy &&
               window.DeuceMateTracking.endingShotOptions(sheetOutcome, pendingStat).indexOf(value) >= 0) {
      chooseEndingShot(value, [], -1);
    } else if (command === "player" && pendingStat && sheetStep === 3 &&
               (value === null || window.DeuceMateTracking.attributionChoices(pendingStat, sheetOutcome).includes(value))) {
      commitSheetStat(sheetOutcome, sheetShot, value);
    }
  };

  // Debug handle for console spot-checks (plan's Owner Verification
  // Playbook): neither DeuceMateScoring nor DeuceMateTracking expose a live
  // instance's data, only pure functions — this closes that gap.
  root.__deuceMateDebug = { state: function () { return state; }, stats: function () { return stats; } };

  if (compact) { if (el.setup) el.setup.hidden = true; startMatch(); }
  if (appMode) { trackingEnabled = false; }
  return api;
  } /* end initWatchDemo */

  var demos = document.querySelectorAll("#watch-demo, .watch-demo");
  for (var di = 0; di < demos.length; di++) initWatchDemo(demos[di]);
})();
