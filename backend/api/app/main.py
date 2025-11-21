"""
FinSight API - FastAPI Backend
Main application entry point
"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
import logging

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Create FastAPI app
app = FastAPI(
    title="FinSight API",
    description="AI-Powered Financial Analytics Dashboard API",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc"
)

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000"],  # Frontend URL
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Health check endpoint
@app.get("/health")
async def health_check():
    """Health check endpoint for monitoring"""
    return {"status": "healthy", "service": "finsight-api"}

# Root endpoint
@app.get("/")
async def root():
    """Root endpoint"""
    return {"message": "Welcome to FinSight API", "version": "1.0.0"}

# TODO: Include routers for different modules
# from .routes.markets import router as markets_router
# from .routes.ml import router as ml_router
# from .routes.watchlist import router as watchlist_router

# app.include_router(markets_router, prefix="/api/v1/markets", tags=["markets"])
# app.include_router(ml_router, prefix="/api/v1/ml", tags=["ml"])
# app.include_router(watchlist_router, prefix="/api/v1/watchlist", tags=["watchlist"])

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)