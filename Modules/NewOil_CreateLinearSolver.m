function ls = NewOil_CreateLinearSolver(mode, tol, maxit, p, tau, threads)
% Configure once per production run; no changes to timestep or Newton logic.
switch upper(mode)
    case 'BACKSLASH'
        ls = BackslashSolverAD();
    case 'AMGCL_CPR'
        assert(isscalar(tol) && isfinite(tol) && tol > 0 && tol < 1);
        assert(isscalar(maxit) && isfinite(maxit) && maxit >= 1 && maxit == fix(maxit));
        assert(isscalar(p) && isfinite(p) && p >= 1 && p == fix(p));
        assert(isscalar(tau) && isfinite(tau) && tau > 0);
        assert(isscalar(threads) && isfinite(threads) && threads >= 1 && threads == fix(threads));
        mrstModule add linearsolvers
        ls = AMGCL_CPRSolverAD('tolerance', tol, 'maxIterations', maxit);
        ls.setSRelaxation('ilut');
        ls.amgcl_setup.s_ilut_p = p;
        ls.amgcl_setup.s_ilut_tau = tau;
        ls.amgcl_setup.nthreads = threads;
        fprintf('AMGCL-CPR | ILUT p=%d tau=%.6g | tol=%.6g maxit=%d threads=%d\n', p,tau,tol,maxit,threads);
    otherwise
        error('Unknown LINEAR_SOLVER: %s', mode);
end
fprintf('Production linear solver: %s\n', class(ls));
end
