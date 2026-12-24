function mask=NewOil_GasDiagnostics(path,id,t,st,model,tol,previous)
% Reference pore volume weighting, consistent with NewOil_BalanceReport.
mask=previous;
try
    ph=model.getPhaseNames(); ig=find(ph=='G'); assert(numel(ig)==1);
    sg=st.s(:,ig); pv=model.operators.pv(:); p=st.pressure(:);
    assert(numel(sg)==numel(pv) && numel(p)==numel(pv));
    current=sg>tol;
    if isempty(previous), added=0; lost=0;
    else, added=sum(current & ~previous); lost=sum(previous & ~current); end
    fid=fopen(path,'a'); assert(fid>=0);
    cleanup=onCleanup(@() fclose(fid));
    fprintf(fid,'%d,%.12g,%.12g,%.12g,%.12g,%d,%d,%d,%.12g\n',id,t,min(p)/1e5,max(sg),sum(pv.*sg)/sum(pv),sum(current),added,lost,sum(pv.*sg));
    mask=current;
catch err
    warning('Gas phase diagnostics: %s',err.message);
end
end
