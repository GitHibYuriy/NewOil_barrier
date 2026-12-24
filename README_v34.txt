NewOil v34 - adaptive growth experiment
Run NewOil_Main.m as in v33, with MRST initialized.
Input/NewOil_Numerics_Input.m: DT_GROWTH_MODE = 'ADAPTIVE' (default) or 'FIXED'.
FIXED retains the v33 timestep decision block. ADAPTIVE uses accepted Newton iterations and consecutive easy steps. Retries/control changes reset the streak; difficult accepted steps reduce dt. Calendar-only short easy steps preserve the prior proposed dt without increasing the streak. Rate ramp resets are retained. Missing iteration data cause a conservative hold.
Results/Timestep_Growth.csv (in selected results directory): one row per accepted step; PolicyFactor is the policy multiplier before calendar/ramp/limit overrides; DT_Next_d is the actual proposed next step before next boundary clipping.
Scheduled well controller is unchanged. Restart starts with empty growth history, as a conservative choice. No changes to physical inputs, cut factors, or solver settings. Old results, workspace dumps and old Test_Singular logs excluded.
Runtime validation requires MRST/Octave; not executed in preparation environment.
