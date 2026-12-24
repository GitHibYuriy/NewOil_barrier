function NewOil_NewtonDiagnostics(folder,id,t,dt,cut,attempt,mode,wall,report,status,msg)
% Save raw reports and extract ministep/iteration records without changing solver.
try
    save('-mat7-binary',fullfile(folder,sprintf('Call_%06d.mat',id)), ...
        'id','t','dt','cut','attempt','mode','wall','report','status','msg');
    fid = openCSV(folder,'Timestep_Diagnostics.csv','Call,Time_d,DT_Trial_d,Cut,Attempt,Mode,Wall_s,Status,Message');
    fprintf(fid,'%d,%.12g,%.12g,%d,%d,%s,%.9g,%s,%s\n',id,t,dt,cut,attempt,mode,wall,status,quoteCSV(msg)); fclose(fid);
    if isempty(report) || ~isfield(report,'ControlstepReports'), return; end
    cr=report.ControlstepReports;
    for c=1:numel(cr)
        r=item(cr,c);
        if ~isstruct(r) || ~isfield(r,'StepReports'), continue; end
        sr=r.StepReports;
        for j=1:numel(sr)
            m=item(sr,j);
            if ~isstruct(m), continue; end
            fid=openCSV(folder,'Ministep_Diagnostics.csv','Call,ControlStep,Ministep,DT_d,LocalTime_d,Converged,Iterations,InternalCuts');
            fprintf(fid,'%d,%d,%d,%.12g,%.12g,%g,%g,%g\n',id,c,j,num(m,'Timestep')/86400,num(m,'LocalTime')/86400,num(m,'Converged'),num(m,'Iterations'),num(r,'MinistepCuttingCount')); fclose(fid);
            if ~isfield(m,'NonlinearReport'), continue; end
            nr=m.NonlinearReport;
            for k=1:numel(nr)
                a=item(nr,k); if ~isstruct(a), continue; end
                l=struct(); if isfield(a,'LinearSolver'), l=a.LinearSolver; end
                residual=''; if isfield(a,'Residuals'), residual=encode(a.Residuals); end
                conv=''; if isfield(a,'ResidualsConverged'), conv=encode(a.ResidualsConverged); end
                fid=openCSV(folder,'Newton_Diagnostics.csv','Call,ControlStep,Ministep,Entry,Converged,Failure,Assembly_s,LinearSolver_s,LinearSolution_s,Residuals,ResidualsConverged');
                fprintf(fid,'%d,%d,%d,%d,%g,%g,%.9g,%.9g,%.9g,%s,%s\n',id,c,j,k,num(a,'Converged'),num(a,'Failure'),num(a,'AssemblyTime'),num(l,'SolverTime'),num(l,'LinearSolutionTime'),quoteCSV(residual),quoteCSV(conv)); fclose(fid);
            end
        end
    end
catch e
    warning('Newton diagnostics error: %s',e.message);
end
end
function v=item(a,k)
if iscell(a), v=a{k}; else, v=a(k); end
end
function v=num(a,k)
v=NaN; if isstruct(a) && isfield(a,k) && isscalar(a.(k)) && (isnumeric(a.(k)) || islogical(a.(k))), v=double(a.(k)); end
end
function s=encode(v)
try, s=jsonencode(v); catch, s='See raw MAT report'; end
end
function s=quoteCSV(s)
s=['"',strrep(strrep(strrep(s,sprintf('\n'),' '),sprintf('\r'),' '),'"','""'),'"'];
end
function fid=openCSV(folder,name,header)
p=fullfile(folder,name); fresh=exist(p,'file')~=2; fid=fopen(p,'a'); assert(fid>=0,'Cannot open diagnostic CSV'); if fresh, fprintf(fid,'%s\n',header); end
end
