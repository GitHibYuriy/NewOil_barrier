classdef NewOil_NonLinearSolver < NonLinearSolver
    % Diagnostic wrapper and optional early termination.
    properties
        earlyCutEnabled = false;
        earlyCutMinIter = 5;
        earlyCutBadCount = 6;
        earlyCutWindow = 3;
        earlyCutLateIter = 13;
        earlyCutLateBadCount = 4;
        logFile = '';
        callId = 0;
        startDay = 0;
        ministepId = 0;
        residualAmplification = NaN;
        failedMinistep = false;
    end
    methods
        function solver = NewOil_NonLinearSolver()
            solver@NonLinearSolver();
        end
        function initializeLog(solver)
            fid = fopen(solver.logFile, 'w');
            assert(fid >= 0, 'Cannot create Newton_Live.csv');
            fprintf(fid, ['Call,Time_d,Ministep,DT_d,Entry,MinistepConverged,' ...
                'Iterations,Converged,Failure,Solved,Assembly_s,LinearSolver_s,' ...
                'Residuals,ResidualsConverged\n']);
            fclose(fid);
        end
        function [state, failure, report] = solveMinistep(solver, model, state, state0, dt, drivingForces)
            solver.ministepId = solver.ministepId + 1;
            if solver.earlyCutEnabled
                [state, failure, report] = solver.solveEarlyMinistep(model, state, state0, dt, drivingForces);
            else
                [state, failure, report] = solveMinistep@NonLinearSolver(solver, model, state, state0, dt, drivingForces);
            end
            % Keep failed-ministep residual statistics in memory, before MRST throws.
            if isfield(report,'Converged') && ~report.Converged
                solver.failedMinistep = true;
                if isfield(report,'NonlinearReport')
                    d = NewOil_ResidualAmplification(report.NonlinearReport);
                    if ~isnan(d)
                        if isnan(solver.residualAmplification), solver.residualAmplification=d;
                        else, solver.residualAmplification=max(solver.residualAmplification,d); end
                    end
                end
            end
            % This executes before solveTimestep can throw on nonconvergence.
            try
                fid = fopen(solver.logFile, 'a');
                assert(fid >= 0, 'Cannot append Newton_Live.csv');
                cleanup = onCleanup(@() fclose(fid));
                nr = report.NonlinearReport;
                for k = 1:numel(nr)
                    r = nr{k};
                    l = struct();
                    if isfield(r,'LinearSolver'), l = r.LinearSolver; end
                    fprintf(fid, '%d,%.12g,%d,%.12g,%d,%g,%g,%g,%g,%g,%.9g,%.9g,%s,%s\n', ...
                        solver.callId,solver.startDay,solver.ministepId,dt/86400,k, ...
                        report.Converged,report.Iterations,scalarField(r,'Converged'), ...
                        scalarField(r,'Failure'),scalarField(r,'Solved'), ...
                        scalarField(r,'AssemblyTime'),scalarField(l,'SolverTime'), ...
                        jsonField(r,'Residuals'),jsonField(r,'ResidualsConverged'));
                end
                clear cleanup;
            catch err
                warning('NewOil live diagnostic error: %s',err.message);
            end
        end
        function [state, failure, report] = solveEarlyMinistep(solver, model, state, state0, dt, drivingForces)
            % Attempt to solve a single mini timestep while trying to avoid
            % stagnation or oscillating residuals.
            solver.relaxationParameter = solver.maxRelaxation;
            solver.convergenceIssues = false;
            if model.stepFunctionIsLinear
                maxIts = 0;
            else
                maxIts = solver.maxIterations;
            end
            reports = cell(maxIts + 1, 1);
            badHistory = nan(maxIts + 1, 1);
            earlyCut = false;
            % Prepare model and state for solution of time-step. Note that
            % since we do not return model here, any changes to model are
            % not persistent.
            [model, state] = model.prepareTimestep(state, state0, dt, drivingForces);
            storeIntermediateStates = solver.reportLevel > 2;
            for i = 1:(maxIts + 1)
                % If we are past maximum number of iterations, step function will
                % just check convergence and return
                [state, stepReport] = ...
                    model.stepFunction(state, state0, dt, drivingForces, ...
                    solver.LinearSolver, solver, ...
                    i);
                converged  = stepReport.Converged;
                failure    = stepReport.Failure;
                reports{i} = stepReport;
                if storeIntermediateStates
                    % We store the output of the nonlinear solve. Can be
                    % very expensive in terms of memory!
                    reports{i}.state = state;
                end
                if converged
                    break
                end
                if failure
                    break
                end

                if isfield(stepReport,'ResidualsConverged') && ~isempty(stepReport.ResidualsConverged)
                    badHistory(i) = sum(~stepReport.ResidualsConverged(:));
                end
                wcut = solver.earlyCutWindow;
                if i >= solver.earlyCutMinIter && i >= wcut && i <= maxIts
                    threshold = solver.earlyCutBadCount;
                    if i >= solver.earlyCutLateIter
                        threshold = solver.earlyCutLateBadCount;
                    end
                    if all(badHistory(i-wcut+1:i) >= threshold)
                        earlyCut = true;
                        fprintf('EARLY CUT | Call=%d | t=%.6f d | dt=%.6f d | iteration=%d | bad=%d | threshold=%d\n', ...
                            solver.callId,solver.startDay,dt/86400,i,badHistory(i),threshold);
                        break;
                    end
                end

                if i > 1 && solver.enforceResidualDecrease
                    if all(stepReport.Residuals >= prev_best)
                        % We are not seeing reduction, but rather increase in the
                        % residuals. Break and let the solver decide to either
                        % abort or cut the timestep.
                        break;
                    end
                end
                prev_best = stepReport.Residuals;

                if solver.useRelaxation || solver.useLinesearch || solver.alwaysUseStabilization
                    % Store residual history during nonlinear loop to detect
                    % stagnation or oscillations in residuals.
                    if i == 1
                        res = nan(maxIts + 1, numel(stepReport.Residuals));
                    end
                    res(i, :) = stepReport.Residuals;

                    isOk = stepReport.ResidualsConverged;
                    isOscillating = solver.checkForOscillations(res, i);
                    isStagnated = solver.checkForStagnation(res, i);
                    % We will use relaxations if all non-converged residuals are
                    % either stagnating or oscillating.
                    bad = (isOscillating | isStagnated);
                    rfactor = solver.oscillationThreshold;
                    relax = sum(bad & ~isOk) >= rfactor*sum(~isOk) && ~all(isOk);
                    if relax
                        if solver.verbose > 0 && ~solver.convergenceIssues
                            fprintf('Convergence issues detected:');
                            if solver.useLinesearch
                                fprintf(' Activating line-search.\n');
                            else
                                fprintf(' Activating relaxation.\n');
                            end
                        end
                        solver.convergenceIssues = true;
                        if isempty(solver.relaxationDecrement)
                            dw = solver.relaxationIncrement;
                        else
                            dw = solver.relaxationDecrement;
                        end
                        solver.relaxationParameter = max(solver.relaxationParameter - dw, solver.minRelaxation);
                    else
                        dw = solver.relaxationIncrement;
                        solver.relaxationParameter = min(solver.relaxationParameter + dw, solver.maxRelaxation);
                    end
                end
            end
            % If we converged, the last step may not have solved anything
            if isfield(reports{i}, 'Solved')
                its = i - double(~reports{i}.Solved);
            else
                its = i - converged;
            end
            reports = reports(~cellfun(@isempty, reports));
            solver.convergenceIssues = false;
            if converged
                [state, r] = model.updateAfterConvergence(state0, state, dt, drivingForces);
                reports{end}.FinalUpdate = r;
            end
            report = struct('NonlinearReport', {reports}, ...
                            'Converged',       converged, ...
                            'Timestep',        dt, ...
                            'Iterations',      its, ...
                            'EarlyCut',        earlyCut);
        end

    end
end

function v = scalarField(s,k)
    v = NaN;
    if isstruct(s) && isfield(s,k) && isscalar(s.(k)) && ...
            (isnumeric(s.(k)) || islogical(s.(k)))
        v = double(s.(k));
    end
end

function q = jsonField(s,k)
    q = '';
    if isfield(s,k), q = jsonencode(s.(k)); end
    q = ['"',strrep(q,'"','""'),'"'];
end

% solveEarlyMinistep adapted from MRST NonLinearSolver.m.
%{
Copyright 2009-2026 SINTEF Digital, Mathematics & Cybernetics.

This file is part of The MATLAB Reservoir Simulation Toolbox (MRST).

MRST is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

MRST is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with MRST.  If not, see <http://www.gnu.org/licenses/>.
%}