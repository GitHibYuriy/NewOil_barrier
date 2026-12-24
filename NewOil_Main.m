% NewOil_Radial_v26 Fetkovich - modular R-Z prototype (GNU Octave / MRST)
clear; clc;
% === TOTAL SIMULATION TIMER ===
NewOil_StartTime = tic;
rootDir = fileparts(mfilename('fullpath'));
addpath(rootDir); addpath(fullfile(rootDir,'Modules'));
mrstModule add ad-core ad-props ad-blackoil deckformat
inputDir = fullfile(rootDir,'Input');
run(fullfile(inputDir,'NewOil_Output_Input.m'));
if exist('mrstVerbose','file')
    mrstVerbose(DEBUG_MODE);
end
resultDir = NewOil_SelectResultsDir(fullfile(rootDir,'Results'));
RESULT_DIRECTORY = resultDir;
fprintf('Selected results directory: %s\n', resultDir);
% Scripts share the main workspace; split from validated v20 stages.
run(fullfile(rootDir,'Modules','NewOil_Grid.m'));
run(fullfile(rootDir,'Modules','NewOil_PVT_Tables.m'));
run(fullfile(rootDir,'Modules','NewOil_Operators.m'));
run(fullfile(rootDir,'Modules','NewOil_PVT.m'));
run(fullfile(rootDir,'Modules','NewOil_InitialState.m'));
if DEBUG_MODE
disp('=== CHECK INITIAL STATE ===');

[I,J] = ind2sub(model.G.cartDims, model.G.cells.indexMap);
idx = find(I == 1 & J <= 18);

disp('Cell    Layer    Sw    So    Sg');
disp([idx(:), J(idx(:))(:), state0.s(idx,:)]);


end

% Optional: run(fullfile(rootDir,'Modules','NewOil_StaticTest.m'));
run(fullfile(rootDir,'Modules','NewOil_Wells.m'));
run(fullfile(rootDir,'Modules','NewOil_Aquifer.m'));
% Reporting metadata only; no changes to simulation parameters.
reportInfo = struct();
reportInfo.perf_k = WELL_PERF_K;
reportInfo.kh_md = KR_UPPER_MD;
reportInfo.skin = 5.5; % requested report value; not applied to well WI
reportInfo.well_wi_mdm = WELL_WI_MDM;
reportInfo.anisotropy_kh_kv = KR_UPPER_MD / (KZ_UPPER_MD * KV_MULTIPLIER);
reportInfo.bhp_bar = NaN; % no simulated BHP at t=0
reportInfo.oil_rate_m3_day = NaN;
reportInfo.water_rate_m3_day = NaN;
reportInfo.liquid_rate_m3_day = NaN; % populated by production module when available
reportInfo.barrier_i = BARRIER_I;
reportInfo.barrier_enabled = BARRIER_ENABLED;
reportInfo.barrier_outer_radius_m = rEdge(BARRIER_I(2)+1);
reportInfo.aquifer_enabled = logical(ENABLE_AQUIFER);
% Reference properties are taken from the last row of the loaded PVT6 table.
assert(isfield(fluidInput, 'PVT6') && isnumeric(fluidInput.PVT6) ...
    && size(fluidInput.PVT6, 2) >= 5 && ~isempty(fluidInput.PVT6), ...
    'PVT6 data must contain at least five numeric columns');
reportInfo.saturation_pressure_bar = fluidInput.PVT6(end,1) / 100; % kPa -> bar
reportInfo.oil_viscosity_mpas = fluidInput.PVT6(end,5); % cP = mPa*s
assert(isfinite(reportInfo.saturation_pressure_bar) && ...
       isfinite(reportInfo.oil_viscosity_mpas), ...
       'Invalid oil saturation pressure or viscosity from PVT6');
fprintf('Report PVT: Pb = %.6f bar; muO = %.6f mPa*s\n', ...
    reportInfo.saturation_pressure_bar, reportInfo.oil_viscosity_mpas);
reportInfo.outer_pressure_bar = NaN;
reportInfo.drawdown_bar = NaN;
reportInfo.productivity_m3_day_bar = NaN; % requires a defined pressure drawdown

fprintf('\n[NewOil_Main] INITIAL BALANCE REPORT\n');
NewOil_BalanceReport(state0,modelEq,fluid,rock,state0,AQ_CT,0,0,0,0,resultDir,reportInfo);
run(fullfile(rootDir,'Modules','NewOil_Adaptive.m'));
% Final report: only accepted production states are used.
if isempty(qO11) || isempty(qW11) || isempty(bhp11)
    error('Cannot generate final balance: production history is empty');
end
reportInfo.oil_rate_m3_day = qO11(end);
reportInfo.water_rate_m3_day = qW11(end);
reportInfo.liquid_rate_m3_day = qO11(end) + qW11(end);
reportInfo.bhp_bar = bhp11(end); % bar, already at W9.refDepth

% Final productivity based on outer radial cell (I=Nr, K=1).
% Refer outer-cell pressure hydrostatically to the WOC datum.
% This is a reporting-only calculation; no simulation state is modified.
assert(abs(W9.refDepth - EQUIL_WOC_DEPTH_M) < 1e-8, ...
    'BHP reference depth must equal WOC depth for this report');
outerCell = Nr;
pOuterPa = state11.pressure(outerCell); % Pa
rhoWater = fluid.rhoWS * fluid.bW(pOuterPa); % in-situ kg/m3
zOuter = cellDepth(outerCell); % m, positive downward
pOuterWOC_bar = (pOuterPa + rhoWater * 9.80665 * ...
    (EQUIL_WOC_DEPTH_M - zOuter)) / barsa;
reportInfo.outer_pressure_bar = pOuterWOC_bar;
reportInfo.drawdown_bar = pOuterWOC_bar - reportInfo.bhp_bar;
reportInfo.productivity_m3_day_bar = NaN;
reportInfo.barrier_inner_radius_m = rEdge(BARRIER_I(1));
if isfinite(reportInfo.drawdown_bar) && reportInfo.drawdown_bar > 0
    reportInfo.productivity_m3_day_bar = ...
        reportInfo.liquid_rate_m3_day / reportInfo.drawdown_bar;
else
    warning('Non-positive or invalid final drawdown: productivity set to N/A');
end

fprintf('\n[NewOil_Main] FINAL BALANCE REPORT\n');
NewOil_BalanceReport(state11,modelProd,fluid,rock,state0,AQ_CT, ...
    sum(qO11.*dtDone11/day),sum(qW11.*dtDone11/day), ...
    sum(qG11.*dtDone11/day),t11/day,resultDir,reportInfo);

run(fullfile(rootDir,'Modules','NewOil_Results.m'));
run(fullfile(rootDir,'Modules','NewOil_Save.m'));
% Final metadata report: OWC is read from deck EQUIL, if present.
owcReport = NaN;
if isfield(deckFluid,'SOLUTION') && isfield(deckFluid.SOLUTION,'EQUIL')
    equilReport = deckFluid.SOLUTION.EQUIL;
    if size(equilReport,2)>=3, owcReport = equilReport(1,3); end
end
NewOil_ModelParametersReport( ...
    RESULT_DIRECTORY, ...
    fluidInput, ...
    rEdge, ...
    reportInfo.aquifer_enabled, ...
    BARRIER_ENABLED, ...
    BARRIER_I, ...
    BARRIER_K, ...
    rock, ...
    milli*darcy, ...
    INITIAL_PRESSURE_KPA, ...
    INITIAL_REFERENCE_DEPTH_M, ...
    owcReport);
    % Final aquifer characteristics
    
NewOil_AquiferReport( ...
    RESULT_DIRECTORY, ...
    AQ_CT, ...
    milli*darcy, ...
    barsa, ...
    day);
% === TOTAL SIMULATION TIME ===

elapsedTime = toc(NewOil_StartTime);

elapsedHours = floor(elapsedTime / 3600);
elapsedMinutes = floor(mod(elapsedTime, 3600) / 60);
elapsedSeconds = mod(elapsedTime, 60);

fprintf('\n========================================\n');
fprintf('=== TOTAL SIMULATION TIME ===\n');
fprintf('Elapsed time: %02d:%02d:%06.3f\n', ...
    elapsedHours, elapsedMinutes, elapsedSeconds);
fprintf('Total seconds: %.3f\n', elapsedTime);
fprintf('Total minutes: %.3f\n', elapsedTime / 60);
fprintf('========================================\n');    