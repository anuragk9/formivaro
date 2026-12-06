from fastapi import FastAPI
app = FastAPI(title="Formivaro AI Service", version="0.1.0")

@app.get("/health")
def health():
    return {"service": "formivaro-ai", "status": "UP", "inference": "NOT_CONFIGURED"}
