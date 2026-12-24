function [g,streak,reason,moderateStreak,moderatePrev,moderateCount]=NewOil_TimestepGrowth(n,streak,retry,calendar,modeChanged,cfg,moderateStreak,moderatePrev)
% Pure growth policy; no solver calls or state changes.
if retry || modeChanged
    streak=0; g=cfg.retryFactor; reason='RETRY_OR_CONTROL';
    if isfinite(n) && n>=cfg.hard, g=min(g,cfg.hardFactor); end
elseif ~isfinite(n)
    streak=0; g=1; reason='UNKNOWN_ITERATIONS';
elseif n>=cfg.hard
    streak=0; g=cfg.hardFactor; reason='HARD';
elseif calendar
    % A shortened calendar step is not evidence of increased capacity.
    g=1; reason='CALENDAR';
    if n>cfg.easy, streak=0; end
elseif n>cfg.easy+1
    streak=0; g=1; reason='MODERATE';
elseif n>cfg.easy
    streak=0; g=min(cfg.fixed,cfg.maxFactor); reason='NORMAL';
else
    streak=streak+1;
    k=find(cfg.thresholds<=streak,1,'last');
    g=min(cfg.factors(k),cfg.maxFactor); reason='EASY_STREAK';
end
% Independent moderate history; original growth decisions remain unchanged
% when moderateFactor=1. Reset after a growth attempt to require fresh evidence.
moderateCount=0;
if strcmp(reason,'MODERATE')
    if isfinite(moderatePrev) && n<=moderatePrev
        moderateStreak=moderateStreak+1;
    else
        moderateStreak=1;
    end
    moderatePrev=n;
    moderateCount=moderateStreak;
    if cfg.moderateFactor>1 && moderateStreak>=cfg.moderateThreshold
        g=min(cfg.moderateFactor,cfg.maxFactor);
        reason='MODERATE_STREAK';
        moderateStreak=0; moderatePrev=NaN;
    end
else
    moderateStreak=0; moderatePrev=NaN;
end
end
