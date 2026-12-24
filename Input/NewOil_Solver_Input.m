% Experimental solver settings (legacy controller only).
SOLVER_MAX_ITERATIONS = 15;
SOLVER_MAX_TIMESTEP_CUTS = 0; % external controller owns timestep cuts
SOLVER_RELAXATION = true;
SOLVER_LINESEARCH = false;
SOLVER_LIMIT_UPDATES = false; % baseline first; enable for second experiment
SOLVER_DP_MAX_REL = 0.20;
SOLVER_DRS_MAX_REL = 0.20;
SOLVER_DS_MAX_ABS = 0.05;

% v33: capture ministep reports before MRST throws on nonconvergence.
NEWTON_LIVE_DIAGNOSTICS = true;
% Experimental early termination (calibrated on BASE).
EARLY_CUT_ENABLED = true;
EARLY_CUT_MIN_ITER = 5;
EARLY_CUT_BAD_COUNT = 6;
EARLY_CUT_WINDOW = 3;
EARLY_CUT_LATE_ITER = 13;
EARLY_CUT_LATE_BAD_COUNT = 4;

% Linear solver selection (production controller, both schedule modes).
% BACKSLASH: original direct solver; AMGCL_CPR: iterative CPR via MEX.
LINEAR_SOLVER = 'AMGCL_CPR';
% Relative linear residual tolerance (>0); smaller is stricter, may cost more.
AMGCL_TOLERANCE = 1e-3;
% Positive integer: maximum linear iterations per solve.
AMGCL_MAX_ITERATIONS = 200;
% Full-system ILUT preconditioner: p >= 1 controls fill, tau > 0 drop tolerance.
% Larger p or smaller tau may improve robustness at higher memory/time cost.
AMGCL_ILUT_P = 2;
AMGCL_ILUT_TAU = 0.001;
% Positive integer: requested AMGCL worker threads.
AMGCL_THREADS = 4;
