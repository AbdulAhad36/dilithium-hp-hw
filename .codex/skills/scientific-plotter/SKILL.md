---
name: scientific-plotter
description: Produce thesis figures from real Dilithium case files, routed reports and coverage results with reproducible datasets, units and publication quality exports.
---

Use Python, Matplotlib and SciencePlots. Keep the source script and data or an immutable source path with SHA256 under `docs/report/internal/`. Use a local Matplotlib cache. Prefer vector drawings for architecture and native Word tables for exact values.

1. Check case identity and uniqueness before grouping by operation, security level and build. For Sign keep retries and identify the fastest observed case and mean separately. For Verify specify valid only or the full mixture. Reconcile sums against the source.
2. Plot comparable quantities. Keep simulated clocks, derived time, FPGA cycles and host round trip separate. Label frequency, device and units. Use a zero baseline for magnitude bars. Never stack overlapping engine times, or aggregate LUTs and ALMs.
3. Use a white background, readable serif labels, distinguishable line styles and restrained colour. Use SciencePlots with the science and ieee styles and no-latex if needed. Check legibility at the actual Word width.
4. Export SVG and PDF and a high resolution PNG when required. Record dataset, filters, arithmetic and rounding in the source register. Verify one plotted value independently and inspect every rendered figure and caption.
