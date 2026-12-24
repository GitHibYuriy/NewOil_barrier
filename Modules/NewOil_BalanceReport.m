function out = NewOil_BalanceReport(st, model, fluid, rock, st0, aq, Np, Wp, Gp, timeD, resultDir, characteristics)

% === DIAGNOSTIC: BALANCE REPORT CALL SOURCE ===
if NewOil_DebugEnabled()
stk = dbstack();

fprintf('\n');
fprintf('====================================================\n');
fprintf('BALANCE REPORT CALLED: t = %.6f days\n', timeD);

if numel(stk) >= 2
    fprintf('CALLER FILE : %s\n', stk(2).file);
    fprintf('CALLER LINE : %d\n', stk(2).line);
else
    fprintf('CALLER      : Octave command line / unknown\n');
end

fprintf('====================================================\n');
end
% === END DIAGNOSTIC ===

% CMG-style inventory calculated from actual MRST grid/state/PVT.
% Units: M rm3 = 1e3 reservoir m3, M m3 = 1e3 surface m3,
% MM m3 = 1e6 surface m3, kPa, %. No IMEX inventory constants used.
% Optional 12th argument: characteristics struct with model/well metadata.
% Existing 11-argument calls remain valid; missing values are marked N/A.
if nargin < 12 || isempty(characteristics), characteristics = struct(); end
assert(isstruct(characteristics) && isscalar(characteristics), ...
       'characteristics must be a scalar struct');
pv = model.operators.pv(:); p=st.pressure(:); n=numel(pv);
assert(numel(p)==n && numel(rock.poro)==n);
ph=model.getPhaseNames(); iw=find(ph=='W');io=find(ph=='O');ig=find(ph=='G');
assert(numel(iw)==1 && numel(io)==1 && numel(ig)==1);
sw=st.s(:,iw); so=st.s(:,io); sg=st.s(:,ig);
assert(all(isfinite(p)) && all(isfinite(st.s(:))));
% Black-oil bX are inverse FVF: surface volume / reservoir volume.
bw = fluid.bW(p);

if isfield(st,'rs')
    rs = st.rs(:);
else
    rs = zeros(n,1);
end

bo = fluid.bO(p,rs,false(n,1));

bg = fluid.bG(p);
if isscalar(bw),bw=repmat(bw,n,1);end
if isscalar(bo),bo=repmat(bo,n,1);end
if isscalar(bg),bg=repmat(bg,n,1);end
bw=bw(:);bo=bo(:);bg=bg(:);
assert(all(isfinite([bw;bo;bg])) && all([bw;bo;bg]>0));
pvHC=pv.*(so+sg); volO=pv.*so;volW=pv.*sw;volG=pv.*sg;
sto=sum(volO.*bo);gasFree=sum(volG.*bg);gasDiss=sum(volO.*bo.*rs);
% Mobile oil approximation from SWOF endpoint Sor=1-Sw(krOW=0)=0.34.
% This is a relperm-endpoint estimate, NOT an exact CMG mobile-STO definition.
Sor=0.34;
mobileSTO=sum(pv.*max(so-Sor,0).*bo);
baseSTO=NaN; baseMobileSTO=NaN; baseGas=NaN; baseWater=NaN;
if timeD>0
 p0=st0.pressure(:);rs0=zeros(n,1);
 if isfield(st0,'rs'),rs0=st0.rs(:);end
 try,b0=fluid.bO(p0,rs0,false(n,1));
 catch,b0=fluid.bO(p0,rs0);end
 if isscalar(b0),b0=repmat(b0,n,1);end
 baseSTO=sum(pv.*st0.s(:,io).*b0(:));
 baseMobileSTO=sum(pv.*max(st0.s(:,io)-Sor,0).*b0(:));
 try,bg0=fluid.bG(p0);catch,bg0=bg;end
 if isscalar(bg0),bg0=repmat(bg0,n,1);end
 baseGas=sum(pv.*st0.s(:,ig).*bg0(:))+sum(pv.*st0.s(:,io).*b0(:).*rs0);
 try,bw0=fluid.bW(p0);catch,bw0=bw;end
 if isscalar(bw0),bw0=repmat(bw0,n,1);end
 baseWater=sum(pv.*st0.s(:,iw).*bw0(:));
end
out=struct('time_d',timeD,'pore_volume_m3',sum(pv), ...
 'hc_pore_volume_m3',sum(pvHC),'stock_tank_oil_m3',sto, ...
 'mobile_sto_est_m3',mobileSTO,'total_gas_sm3',gasFree+gasDiss, ...
 'free_gas_sm3',gasFree,'water_surface_m3',sum(volW.*bw), ...
 'reservoir_oil_m3',sum(volO),'reservoir_gas_m3',sum(volG), ...
 'reservoir_water_m3',sum(volW),'water_influx_m3',aq.cumulative, ...
 'pressure_pv_kpa',sum(pv.*p)/sum(pv)/1000, ...
 'pressure_hc_kpa',sum(pvHC.*p)/max(sum(pvHC),eps)/1000, ...
 'oil_saturation_pct',100*sum(volO)/sum(pv), ...
 'gas_saturation_pct',100*sum(volG)/sum(pv), ...
 'water_saturation_pct',100*sum(volW)/sum(pv), ...
 'cumulative_oil_sm3',Np,'cumulative_water_sm3',Wp, ...
 'cumulative_gas_sm3',Gp);
if timeD==0,label='INITIAL';else,label='FINAL';end
lines={};
% All data rows use fixed-width columns (42 + 1 + 18 + 1 + 18).
% Columns: Parameter | Value | Unit. Compatible with fixed-width Excel import.
fmt = '%-42s %18s %-18s';
lines{end+1}='=== MODEL MAIN CHARACTERISTICS ===';
lines{end+1}=sprintf(fmt, 'Parameter', 'Value', 'Unit');
lines{end+1}=repmat('-',1,80);

% Oil PVT properties first.
fields={'saturation_pressure_bar','Oil saturation pressure','bar'; ...
        'oil_viscosity_mpas','Oil viscosity','mPa*s'};
for j=1:size(fields,1)
    key=fields{j,1}; titleText=fields{j,2}; unitText=fields{j,3};
    if isfield(characteristics,key) && isnumeric(characteristics.(key)) ...
            && isscalar(characteristics.(key)) && isfinite(characteristics.(key))
        valText=sprintf('%.6f',characteristics.(key));
    else
        valText='N/A';
    end
    lines{end+1}=sprintf(fmt,titleText,valText,unitText);
end

if isfield(characteristics,'perf_k') && ~isempty(characteristics.perf_k)
    pk=characteristics.perf_k(:).';
    if all(diff(pk)==1)
        perfText=sprintf('%d÷%d',pk(1),pk(end));
    else
        perfText=mat2str(pk);
    end
else
    perfText='N/A';
end
lines{end+1}=sprintf(fmt,'Perforated layers K',perfText,'-');

% Rock, completion, well performance and production parameters.
fields={'kh_md','Horizontal permeability','mD'; ...
        'anisotropy_kh_kv','Permeability anisotropy kh/kv','-'; ...
        'skin','Skin factor','-'; ...
        'well_wi_mdm','Completion WI','mD*m'; ...
        'productivity_m3_day_bar','Well productivity index','m3/(day*bar)'; ...
        'outer_pressure_bar','Reservoir pressure at WOC depth','bar'; ...
        'bhp_bar','Bottomhole pressure at WOC depth','bar'; ...
        'drawdown_bar','Pressure drawdown','bar'; ...
        'oil_rate_m3_day','Oil production rate','m3/day'; ...
        'water_rate_m3_day','Water production rate','m3/day'; ...
        'liquid_rate_m3_day','Liquid production rate','m3/day'};
for j=1:size(fields,1)
    key=fields{j,1}; titleText=fields{j,2}; unitText=fields{j,3};
    if isfield(characteristics,key) && isnumeric(characteristics.(key)) ...
            && isscalar(characteristics.(key)) && isfinite(characteristics.(key))
        valText=sprintf('%.6f',characteristics.(key));
    else
        valText='N/A';
    end
    lines{end+1}=sprintf(fmt,titleText,valText,unitText);
end

if isfield(characteristics,'barrier_i') && numel(characteristics.barrier_i)==2
    bi=characteristics.barrier_i;
    barrierText=sprintf('%d÷%d',bi(1),bi(2));
else
    barrierText='N/A';
end
lines{end+1}=sprintf(fmt,'Barrier radial cells',barrierText,'-');

% Barrier radii immediately precede the barrier status.
fields={'barrier_inner_radius_m','Barrier inner radius','m'; ...
        'barrier_outer_radius_m','Barrier outer radius','m'};
for j=1:size(fields,1)
    key=fields{j,1}; titleText=fields{j,2}; unitText=fields{j,3};
    if isfield(characteristics,key) && isnumeric(characteristics.(key)) ...
            && isscalar(characteristics.(key)) && isfinite(characteristics.(key))
        valText=sprintf('%.6f',characteristics.(key));
    else
        valText='N/A';
    end
    lines{end+1}=sprintf(fmt,titleText,valText,unitText);
end
if isfield(characteristics,'barrier_enabled') && isscalar(characteristics.barrier_enabled)
    if characteristics.barrier_enabled, status='ENABLED'; else, status='DISABLED'; end
else
    status='N/A';
end
lines{end+1}=sprintf(fmt,'Barrier status',status,'-');

% Aquifer status
if isfield(characteristics,'aquifer_enabled') && ...
        isscalar(characteristics.aquifer_enabled) && ...
        (islogical(characteristics.aquifer_enabled) || ...
         isnumeric(characteristics.aquifer_enabled))

    if characteristics.aquifer_enabled
        aqStatus='ENABLED';
    else
        aqStatus='DISABLED';
    end
else
    aqStatus='N/A';
end

lines{end+1}=sprintf(fmt,'Aquifer status',aqStatus,'-');

lines{end+1}='';

lines{end+1}=sprintf('=== MRST %s MATERIAL BALANCE at t=%.3f d ===',label,timeD);
lines{end+1}=sprintf(fmt,'Parameter','Value','Unit');
lines{end+1}=repmat('-',1,80);

% Store report rows as {name, numeric value, unit}; format in one place.
rows={};
rows(end+1,:)={'Total Pore Volume',sum(pv)/1e3,'M rm3'};
rows(end+1,:)={'HC. Pore Volume',sum(pvHC)/1e3,'M rm3'};
rows(end+1,:)={'Fluids in Place',NaN,''};
rows(end+1,:)={'  Stock Tank Oil',sto/1e3,'M m3'};
rows(end+1,:)={'  Mobile STO (est.)',mobileSTO/1e3,'M m3'};
rows(end+1,:)={'  Total Gas',(gasFree+gasDiss)/1e6,'MM m3'};
rows(end+1,:)={'  Free Gas',gasFree/1e6,'MM m3'};
rows(end+1,:)={'  Water',sum(volW.*bw)/1e3,'M m3'};
rows(end+1,:)={'  Reservoir Oil',sum(volO)/1e3,'M rm3'};
rows(end+1,:)={'  Reservoir Gas',sum(volG)/1e3,'M rm3'};
rows(end+1,:)={'  Reservoir Water',sum(volW)/1e3,'M rm3'};
rows(end+1,:)={'  Water Influx',aq.cumulative/1e3,'M m3'};
rows(end+1,:)={'Average Pressure',NaN,''};
rows(end+1,:)={'  Total Pore Volume',out.pressure_pv_kpa,'kPa'};
rows(end+1,:)={'  HC. Pore Volume',out.pressure_hc_kpa,'kPa'};
rows(end+1,:)={'Average Saturation',NaN,''};
rows(end+1,:)={'  Oil',out.oil_saturation_pct,'%'};
rows(end+1,:)={'  Gas',out.gas_saturation_pct,'%'};
rows(end+1,:)={'  Water',out.water_saturation_pct,'%'};
rows(end+1,:)={'Percentage Recovery',NaN,''};
if timeD==0
    recovery=[0,0,0,0];
else
    recovery=[100*Np/max(baseSTO,eps), ...
              100*Np/max(baseMobileSTO,eps), ...
              100*Gp/max(baseGas,eps), ...
              100*Wp/max(baseWater,eps)];
end
rows(end+1,:)={'  Stock Tank Oil',recovery(1),'%'};
rows(end+1,:)={'  STO as a % of Mobile Oil',recovery(2),'%'};
rows(end+1,:)={'  Total Gas',recovery(3),'%'};
rows(end+1,:)={'  Water',recovery(4),'%'};
rows(end+1,:)={'Cumulative Injection',NaN,''};
rows(end+1,:)={'  Oil',0,'M m3'};
rows(end+1,:)={'  Gas',0,'MM m3'};
rows(end+1,:)={'  Water',aq.cumulative/1e3,'M m3'};
rows(end+1,:)={'Cumulative Production',NaN,''};
rows(end+1,:)={'  Oil',Np/1e3,'M m3'};
rows(end+1,:)={'  Gas',Gp/1e6,'MM m3'};
rows(end+1,:)={'  Water',Wp/1e3,'M m3'};
for j=1:size(rows,1)
    if isnan(rows{j,2})
        lines{end+1}=sprintf(fmt,rows{j,1},'','');
    else
        lines{end+1}=sprintf(fmt,rows{j,1},sprintf('%.6f',rows{j,2}),rows{j,3});
    end
end
for j=1:numel(lines),fprintf('%s\n',lines{j});end
if exist(resultDir,'dir')~=7,mkdir(resultDir);end
filename=fullfile(resultDir,sprintf('material_balance_%s.txt',lower(label)));
fid=fopen(filename,'w');
if fid>=0
 for j=1:numel(lines),fprintf(fid,'%s\n',lines{j});end
 fclose(fid);
else,warning('Cannot save material balance report: %s',filename);end

% === Additional Excel-friendly CSV report (semicolon-delimited) ===
% Preserve the original TXT and write one row per reported parameter.
csvname = fullfile(resultDir, sprintf('material_balance_%s.csv', lower(label)));
fidcsv = fopen(csvname, 'w');
if fidcsv >= 0
    fprintf(fidcsv, 'Section;Subsection;Parameter;Value;Unit\n');
    section = 'Model Main Characteristics';
    subsection = '';
    for j = 1:numel(lines)
        line = lines{j};
        if ~isempty(strfind(line, '=== MRST '))
            section = sprintf('MRST %s Material Balance', label);
            subsection = '';
            continue;
        end
        if isempty(line) || ~isempty(strfind(line, '=== MODEL MAIN CHARACTERISTICS')) ...
                || ~isempty(regexp(line, '^[-]+$', 'once'))
            continue;
        end
        % Fixed-width layout: %-42s %18s %-18s
        if numel(line) < 62
            continue;
        end
        parameter = strtrim(line(1:42));
        value = strtrim(line(44:61));
        unit = strtrim(line(63:end));
        if isempty(parameter) || strcmp(parameter, 'Parameter')
            continue;
        end
        if isempty(value) && isempty(unit)
            subsection = parameter;
            continue;
        end
        % Quote text columns to preserve literal delimiters and quotes.
        secq = strrep(section, '"', '""');
        subq = strrep(subsection, '"', '""');
        parq = strrep(parameter, '"', '""');
        unitq = strrep(unit, '"', '""');
        fprintf(fidcsv, '"%s";"%s";"%s";%s;"%s"\n', ...
                secq, subq, parq, value, unitq);
    end
    fclose(fidcsv);
else
    warning('Cannot save CSV material balance report: %s', csvname);
end
end
