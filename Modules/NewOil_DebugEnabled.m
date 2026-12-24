function enabled = NewOil_DebugEnabled()
% Preserve verbose output for standalone module calls.
global NEWOIL_DEBUG_MODE;
enabled = isempty(NEWOIL_DEBUG_MODE) || logical(NEWOIL_DEBUG_MODE);
end
