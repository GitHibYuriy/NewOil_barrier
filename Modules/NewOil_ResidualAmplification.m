function d=NewOil_ResidualAmplification(nr)
% Maximum absolute residual relative to first recorded residual.
% NaN means insufficient diagnostics; no division by zero.
d=NaN; r=[];
for k=1:numel(nr)
    if iscell(nr), a=nr{k}; else, a=nr(k); end
    if ~isstruct(a) || ~isfield(a,'Residuals') || isempty(a.Residuals), continue; end
    v=a.Residuals;
    if ~isnumeric(v) || any(isnan(v(:))), continue; end
    r(end+1)=max(abs(v(:)));
end
if numel(r)>=2 && isfinite(r(1)) && r(1)>0
    d=max(r)/r(1);
end
end
