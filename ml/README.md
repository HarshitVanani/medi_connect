# Training notebooks

All three notebooks run in **Google Colab** (Runtime → T4 GPU → Run all). Cell 0 downloads the data by itself (Kaggle via `kagglehub`, RSNA and NLM from their public servers).

| Notebook | What it trains | Main result |
|---|---|---|
| `1_chest_gate.ipynb` | Gate: chest X-ray / other X-ray / not an X-ray (MobileNetV3-Small, Keras → TFLite) | 100% on 3,324 test images; phone-photo stress test 100% |
| `2_chest_findings_v1.ipynb` | 9 findings, NIH text-mined labels + TB database | NIH mean AUROC 0.824; pneumonia 0.779; TB 0.997 (later shown to be a source shortcut) |
| `3_chest_findings_v2_rsna_tb.ipynb` | Pneumonia from RSNA radiologist labels; TB from Shenzhen, external test on Montgomery | Pneumonia 0.858 (PPV 0.82); TB external 0.654, so TB is hidden in the app |

- **Patient-level split:** every image is assigned to train/val/test by an MD5 hash of its patient ID (70/15/15), identical in all notebooks.
- **Conversion:** PyTorch → ONNX → `onnx2tf` (TF converter backend) → float16 TFLite (≈14 MB). The converter swaps the output tensor *names*, so the app picks outputs by shape.
- `gate_metrics.json` and `findings_metrics_v2.json` hold the full numbers.
