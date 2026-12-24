function n=NewOil_ReportIterations(report)
% Same report fields as NewOil_NewtonDiagnostics; sum all ministeps.
% Unknown/malformed reports return NaN, never a falsely easy step.
n=NaN;
if ~isstruct(report) || ~isfield(report,'ControlstepReports'), return; end
cr=report.ControlstepReports; total=0; count=0;
for c=1:numel(cr)
    if iscell(cr), r=cr{c}; else, r=cr(c); end
    if ~isstruct(r) || ~isfield(r,'StepReports'), return; end
    sr=r.StepReports;
    for j=1:numel(sr)
        if iscell(sr), m=sr{j}; else, m=sr(j); end
        if ~isstruct(m) || ~isfield(m,'Iterations'), return; end
        v=m.Iterations;
        if ~isnumeric(v) || ~isscalar(v) || ~isfinite(v) || v<0 || v~=floor(v), return; end
        total=total+v; count=count+1;
    end
end
if count>0, n=total; end
end
