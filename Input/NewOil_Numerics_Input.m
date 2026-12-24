% ========================================================================
% NewOil_Numerics_Input.m
% PURPOSE: Adaptive timestep configuration and simulation calendar start.
%
% MODEL AND DEPENDENCIES:
%   All timestep limits are in days. The actual simulation stop date is read
%   from NewOil_ReportCalendar.csv. The adaptive controller grows or cuts
%   steps subject to numerical convergence and water-cut limits. Keep
%   DTMAX_DAYS defined only here; controls use it as compatibility metadata.
%
% PARAMETERS AND UNITS:
%   DTINIT_DAYS: Initial trial timestep [days]
%   DTMIN_DAYS: Minimum permitted timestep [days]
%   DTMAX_DAYS: Maximum permitted timestep [days]
%   DTGROW: Accepted-step growth multiplier [-]
%   MAX_STEP_CUTS: Maximum cuts per trial step [integer]
%   MAX_WCUT_STEP: Maximum water-cut change per step [fraction]
%   START_DATE: Simulation start [YYYY-MM-DD]
%
% INPUT FORMAT: Octave/MATLAB scalar, string, vector, or expression assignments.
% EDITING RULE: Change values only in the active assignments below.
%             Do not change parameter names or derived formulas.
% CONSTRAINTS: DTMIN_DAYS > 0; DTINIT_DAYS > 0;
% DTMAX_DAYS >= DTINIT_DAYS; DTGROW >= 1.
% ========================================================================

DTINIT_DAYS = 0.1;              % initial trial timestep
DTMIN_DAYS = 0.001;            % minimum permitted timestep
DTMAX_DAYS = 31;                  % maximum permitted timestep
DT_SWITCH_DAYS = DTMIN_DAYS;    % first trial after control change
DTGROW = 1.15;                      % accepted-step growth multiplier
DTCUT_FIRST = 0.80;   % First timestep reduction
DTCUT_NEXT  = 0.50;   % Subsequent timestep reductions


MAX_STEP_CUTS = 16;            % maximum cuts per trial step
MAX_WCUT_STEP = 0.02;        % maximum water-cut change per step
START_DATE = '2000-01-01'; % simulation start

assert(DTINIT_DAYS>0 && DTMIN_DAYS>0 && DTMAX_DAYS>=DTINIT_DAYS);
assert(DTGROW>=1 && MAX_STEP_CUTS>=0 && MAX_WCUT_STEP>0);

assert(DT_SWITCH_DAYS >= DTMIN_DAYS && DT_SWITCH_DAYS <= DTMAX_DAYS);

assert(DTCUT_FIRST > 0 && DTCUT_FIRST < 1);
assert(DTCUT_NEXT > 0 && DTCUT_NEXT < 1);

% Diagnostic run: no change to timestep policy.
NEWTON_DIAGNOSTICS = true;

% v33: independent short diagnostic experiment; 0 disables time cap.
NEWOIL_TEST_DAYS = 0; % 0: full calendar with production STOP; >0: test cap in days

% v34: FIXED reproduces v33; ADAPTIVE uses accepted Newton history.
% Applies only to the legacy (non-scheduled) controller.
DT_GROWTH_MODE = 'ADAPTIVE';
DT_EASY_ITER = 3;       % 0..: maximum iterations for an easy step
DT_HARD_ITER = 8;       % > DT_EASY_ITER+1: difficult step threshold
DT_GROWTH_STREAK = [1 3 5 7]; % increasing positive integer streak thresholds
% Growth experiment: L01 = original; L02A = moderate; L02B = aggressive.
% Only growth after easy steps (1-3 Newton iterations) and normal steps
% (4 iterations) changes. Larger factors reach DTMAX faster but may cause
% more rejected trials. Applies only to ADAPTIVE, non-scheduled controller.
% L03A/B: L02B plus moderate-step growth after a non-worsening streak.
TIMESTEP_GROWTH_MODE = 'L03A';
DT_MODERATE_STREAK = 3; % integer >= 2; consecutive moderate steps before growth
DT_MODERATE_FACTOR = 1.0; % 1 disables moderate growth; profile overrides below
switch upper(TIMESTEP_GROWTH_MODE)
    case 'L01'
        DT_GROWTH_FACTORS = [1.15 1.30 1.50 1.75];
        DT_GROWTH_MAX = 1.75;
        DT_NORMAL_GROWTH = 1.15;
    case 'L02A'
        DT_GROWTH_FACTORS = [1.30 1.50 1.75 2.00];
        DT_GROWTH_MAX = 2.00;
        DT_NORMAL_GROWTH = 1.20;
    case {'L02B','L03A','L03B'}
        DT_GROWTH_FACTORS = [1.50 1.75 2.00 2.00];
        DT_GROWTH_MAX = 2.00;
        DT_NORMAL_GROWTH = 1.30;
        if strcmpi(TIMESTEP_GROWTH_MODE,'L03A'), DT_MODERATE_FACTOR=1.10; end
        if strcmpi(TIMESTEP_GROWTH_MODE,'L03B'), DT_MODERATE_FACTOR=1.20; end
    otherwise
        error('Unknown TIMESTEP_GROWTH_MODE: %s', TIMESTEP_GROWTH_MODE);
end
% Moderate range: DT_EASY_ITER+2 through DT_HARD_ITER-1 (5-7 by default).
% Factor in [1, DT_GROWTH_MAX]; larger values risk additional rejections.
% Reset streak after growth, retry, control/rate change, calendar clip,
% non-moderate step or increasing iteration count (current step starts new streak).
assert(isscalar(DT_MODERATE_STREAK) && isfinite(DT_MODERATE_STREAK) && DT_MODERATE_STREAK>=2 && DT_MODERATE_STREAK==floor(DT_MODERATE_STREAK));
assert(isscalar(DT_MODERATE_FACTOR) && isfinite(DT_MODERATE_FACTOR) && DT_MODERATE_FACTOR>=1 && DT_MODERATE_FACTOR<=DT_GROWTH_MAX);
% Factors correspond to streak thresholds [1 3 5 7]; all >= 1.
% DT_NORMAL_GROWTH: multiplier for 4 iterations; >=1, <= DT_GROWTH_MAX.
assert(isfinite(DT_NORMAL_GROWTH) && DT_NORMAL_GROWTH>=1 && DT_NORMAL_GROWTH<=DT_GROWTH_MAX);
DT_AFTER_RETRY = 1.00;  % (0,1]: hold or reduce after any rejected attempt
DT_HARD_FACTOR = 0.80;  % (0,1]: reduce after difficult accepted step
DT_GROWTH_DIAGNOSTICS = true; % write one decision per accepted step
assert(any(strcmpi(DT_GROWTH_MODE,{'FIXED','ADAPTIVE'})));
assert(DT_EASY_ITER>=0 && DT_EASY_ITER==floor(DT_EASY_ITER));
assert(DT_HARD_ITER>DT_EASY_ITER+1 && DT_HARD_ITER==floor(DT_HARD_ITER));
assert(numel(DT_GROWTH_STREAK)==numel(DT_GROWTH_FACTORS) && DT_GROWTH_STREAK(1)==1);
assert(all(diff(DT_GROWTH_STREAK)>0) && all(DT_GROWTH_STREAK==floor(DT_GROWTH_STREAK)));
assert(all(isfinite(DT_GROWTH_FACTORS)) && all(DT_GROWTH_FACTORS>=1) && all(diff(DT_GROWTH_FACTORS)>=0));
assert(isfinite(DT_GROWTH_MAX) && DT_GROWTH_MAX>=1);
assert(DT_AFTER_RETRY>0 && DT_AFTER_RETRY<=1 && DT_HARD_FACTOR>0 && DT_HARD_FACTOR<=1);

% v35: external timestep cut policy (legacy controller only).
% FIXED reproduces v34 cuts; ADAPTIVE uses failed Newton residual history.
DT_CUT_MODE = 'ADAPTIVE';
DT_CUT_RESIDUAL_THRESHOLDS = [10 100]; % positive increasing amplification thresholds
DT_CUT_FIRST_FACTORS = [0.80 0.50 0.30]; % first rejection: normal/difficult/severe, each in (0,1)
DT_CUT_RETRY_FACTORS = [0.50 0.40 0.25]; % subsequent rejection, same classes
DT_CUT_DIAGNOSTICS = true; % write Timestep_Cut.csv for external cuts
GAS_PHASE_DIAGNOSTICS = true; % write Gas_Phase.csv at initial and accepted states
GAS_PHASE_SG_TOL = 1e-8; % gas cell if Sg exceeds this fraction, in [0,1)
assert(any(strcmpi(DT_CUT_MODE,{'FIXED','ADAPTIVE'})));
assert(numel(DT_CUT_RESIDUAL_THRESHOLDS)==2 && all(isfinite(DT_CUT_RESIDUAL_THRESHOLDS)) && all(DT_CUT_RESIDUAL_THRESHOLDS>0) && diff(DT_CUT_RESIDUAL_THRESHOLDS)>0);
assert(numel(DT_CUT_FIRST_FACTORS)==3 && all(DT_CUT_FIRST_FACTORS>0 & DT_CUT_FIRST_FACTORS<1));
assert(numel(DT_CUT_RETRY_FACTORS)==3 && all(DT_CUT_RETRY_FACTORS>0 & DT_CUT_RETRY_FACTORS<1));
assert(isscalar(GAS_PHASE_SG_TOL) && GAS_PHASE_SG_TOL>=0 && GAS_PHASE_SG_TOL<1);

% L07: recognized interpolation exceptions in the legacy controller only.
L07_ENABLED = true; % true: special recovery; false: original L03A retry policy.
L07_EXCEPTION_CUT = 0.25; % (0,1): multiply failed dt; smaller = stronger reduction.
% DTMIN_DAYS is the absolute floor (except existing short calendar steps).
% Recognized exceptions do not consume the ordinary MAX_STEP_CUTS budget.
assert(isscalar(L07_ENABLED) && any(L07_ENABLED==[0 1]));
assert(isscalar(L07_EXCEPTION_CUT) && isfinite(L07_EXCEPTION_CUT) && L07_EXCEPTION_CUT>0 && L07_EXCEPTION_CUT<1);
