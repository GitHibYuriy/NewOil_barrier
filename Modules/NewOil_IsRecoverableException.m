function yes = NewOil_IsRecoverableException(err)
% L07 whitelist: observed nonfinite and complex interpolation arguments.
% Require the interpolation stack frame as well as the exact error pattern.
% Unknown errors remain fatal; do not catch unrelated histc failures.
msg = lower(err.message);
compact = regexprep(msg,'\s','');
nonfinite = (~isempty(strfind(compact,'any(isinf(xi))')) || ...
             ~isempty(strfind(compact,'any(isnan(xi))'))) && ...
             ~isempty(strfind(compact,'assert'));
complexArg = ~isempty(strfind(msg,'histc: x argument must be real-valued, not complex'));
origin = false;
histcOrigin = false;
for k=1:numel(err.stack)
    origin = origin || strcmp(err.stack(k).name,'dinterpq1');
    histcOrigin = histcOrigin || strcmp(err.stack(k).name,'histc');
end
yes = origin && (nonfinite || (complexArg && histcOrigin));
end
