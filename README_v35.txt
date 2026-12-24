NewOil v35 — adaptive external timestep reduction
Based on v34. Growth policy and existing early-cut settings unchanged.
FIXED cut mode reproduces v34 cut factors; ADAPTIVE uses max residual amplification in failed ministeps. Missing data and non-solver rejections use original factors. Requires NEWTON_LIVE_DIAGNOSTICS for adaptive cuts.
Timestep_Cut.csv records actual external cuts; Gas_Phase.csv records initial and accepted states, reference PV weighted gas saturation and volume. Gas cell threshold 1e-8. On restart diagnostics start anew. Scheduled controller unchanged.
No MRST/Octave runtime test available; static review only.
