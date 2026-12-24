function NewOil_L07Log(path,call,t,dt,seconds,event,message)
% Append a single CSV record, escaping error text. Time in days, cost in seconds.
fid=fopen(path,'a'); assert(fid>=0,'Cannot append L07 log');
cleanup=onCleanup(@() fclose(fid));
message=strrep(strrep(strrep(message,char(13),' '),char(10),' '),'"','""');
fprintf(fid,'%d,%.12g,%.12g,%.12g,%s,"%s"\n',call,t,dt,seconds,event,message);
end
