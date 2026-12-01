from contextlib import asynccontextmanager
from fastapi import FastAPI, Depends
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text
from sqlalchemy.orm import Session
from app.database import get_db
from app.skinmatch_ml import runtime as ml_runtime
from app.api import auth, profile, scans, search, saved_products
import os


@asynccontextmanager
async def lifespan(_app: FastAPI):
    """Siapkan sumber daya berat sebelum request pertama.

    Model OCR dulu dimuat malas di dalam `POST /api/scans`, sehingga scan
    pertama menunggu 30-60 detik. Sekarang pemuatan dimulai saat startup di
    thread latar: server tetap melayani `/health`, dan endpoint scan membalas
    503 cepat selama model belum siap.
    """
    ml_runtime.start_loading()
    scans.fail_stale_scans()
    scans.purge_invalid_scans()
    yield


app = FastAPI(
    title="SkinMatch API",
    description="Backend API untuk analisis kecocokan kosmetik",
    version="1.0.0",
    lifespan=lifespan,
)

# Create uploads directory if not exists
os.makedirs("uploads/scans", exist_ok=True)
os.makedirs("uploads/profiles", exist_ok=True)

# Mount static files
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include routers
app.include_router(auth.router)
app.include_router(profile.router)
app.include_router(scans.router)
app.include_router(search.router)
app.include_router(saved_products.router)

@app.get("/")
def root():
    return {"message": "SkinMatch API is running", "version": "1.0.0"}

@app.get("/health")
def health_check(db: Session = Depends(get_db)):
    database = "connected"
    healthy = True
    try:
        # Test database connection
        db.execute(text("SELECT 1"))
    except Exception as e:
        healthy = False
        database = f"error: {str(e)}"

    model_ready = ml_runtime.is_ready()
    return {
        "status": "healthy" if healthy else "unhealthy",
        "database": database,
        # Dipakai klien/ops untuk tahu kapan scan sudah bisa dilayani.
        "model_ready": model_ready,
        "model_load_seconds": ml_runtime.load_seconds(),
        "model_warmup_seconds": ml_runtime.warmup_seconds(),
        "model_error": ml_runtime.load_error(),
    }
