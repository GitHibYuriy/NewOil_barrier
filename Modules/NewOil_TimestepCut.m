function [factor,reason]=NewOil_TimestepCut(mode,cut,d,failed,first,next,thresholds,firstFactors,retryFactors)
% cut is zero for first rejection. Only failed nonlinear solves qualify.
if cut==0, factor=first; else, factor=next; end
reason='FIXED';
if ~strcmpi(mode,'ADAPTIVE'), return; end
if ~failed, reason='NON_SOLVER_OR_UNKNOWN'; return; end
if isnan(d), reason='NO_RESIDUAL_DATA'; return; end
idx=1+sum(d>thresholds);
if cut==0, factor=firstFactors(idx); else, factor=retryFactors(idx); end
names={'NORMAL','DIFFICULT','SEVERE'}; reason=names{idx};
end
