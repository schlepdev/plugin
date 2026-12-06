from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="SCHLEP_", env_file=".env", extra="ignore")

    database_url: str = "postgresql+psycopg://schlep:schlep@localhost:5432/schlep"
    provider: str = "fake"  # fake | sprites
    sprites_token: str | None = None
    sprites_api: str = "https://api.sprites.dev"
    trial_credit_cents: int = 500
    # Price per active box-hour, in cents (see launch plan).
    price_cents_per_hour: dict[str, int] = {"standard": 30, "large": 60, "xl": 120}


@lru_cache
def get_settings() -> Settings:
    return Settings()
