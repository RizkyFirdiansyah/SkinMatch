from pydantic_settings import BaseSettings, SettingsConfigDict

from app.paths import BASE_DIR

class Settings(BaseSettings):
    DATABASE_URL: str
    SECRET_KEY: str
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_DAYS: int = 30
    # Daftar origin dipisah koma, mis. "http://localhost:3000,https://app.example.com".
    # "*" berarti semua origin; saat itu credentials dimatikan karena browser
    # menolak kombinasi wildcard + credentials.
    ALLOWED_ORIGINS: str = "*"

    model_config = SettingsConfigDict(
        env_file=str(BASE_DIR / ".env"),
        extra="ignore",
    )

    @property
    def allowed_origins(self) -> list[str]:
        return [origin.strip() for origin in self.ALLOWED_ORIGINS.split(",") if origin.strip()]

settings = Settings()