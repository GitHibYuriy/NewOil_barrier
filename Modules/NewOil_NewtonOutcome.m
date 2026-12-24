function NewOil_NewtonOutcome(folder,id,status,msg)
try
    p=fullfile(folder,'Call_Outcome.csv'); fresh=exist(p,'file')~=2;
    fid=fopen(p,'a'); assert(fid>=0,'Cannot open outcome CSV');
    if fresh, fprintf(fid,'Call,Outcome,Message\n'); end
    msg=strrep(strrep(strrep(msg,sprintf('\n'),' '),sprintf('\r'),' '),'"','""');
    fprintf(fid,'%d,%s,"%s"\n',id,status,msg); fclose(fid);
catch e
    warning('Newton outcome error: %s',e.message);
end
end
