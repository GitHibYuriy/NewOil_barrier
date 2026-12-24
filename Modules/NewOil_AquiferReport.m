function NewOil_AquiferReport(outputDir, aq, milliDarcy, barsa, day)

fileName = fullfile(outputDir, '00_Model_Parameters.txt');

[fid, msg] = fopen(fileName, 'a');
if fid < 0
    warning('Aquifer report unavailable: %s', msg);
    return;
end

fprintf(fid, '\n=== AQUIFER CHARACTERISTICS ===\n');

fprintf(fid, 'Aquifer status: %d\n', aq.enabled);

if aq.enabled
    fprintf(fid, 'Aquifer method: %s\n', aq.method);
    fprintf(fid, 'Contact area (m2): %.6f\n', aq.A);
    fprintf(fid, 'Inner radius re (m): %.6f\n', aq.re);
    fprintf(fid, 'Outer radius ra (m): %.6f\n', aq.ra);
    fprintf(fid, 'Radius ratio ra/re: %.6f\n', aq.ratio);
    fprintf(fid, 'Thickness (m): %.6f\n', aq.h);
    fprintf(fid, 'Porosity: %.6f\n', aq.phi);
    fprintf(fid, 'Permeability (mD): %.6f\n', aq.k/milliDarcy);
    fprintf(fid, 'Viscosity (cP): %.6f\n', aq.mu/0.001);
    fprintf(fid, 'Compressibility (1/kPa): %.9e\n', aq.ct*1000);
    fprintf(fid, 'Pore volume (m3): %.6f\n', aq.Vp);
    fprintf(fid, 'Capacitance (m3/bar): %.6f\n', aq.C*barsa);
    fprintf(fid, 'Productivity (m3/day/bar): %.6f\n', aq.J*day*barsa);
    fprintf(fid, 'Initial pressure (bar): %.6f\n', aq.pInit/barsa);
    fprintf(fid, 'Final pressure (bar): %.6f\n', aq.pAquifer/barsa);
    fprintf(fid, 'Cumulative water influx (m3): %.6f\n', aq.cumulative);
end

fclose(fid);

fprintf('Aquifer characteristics saved: %s\n', fileName);

end