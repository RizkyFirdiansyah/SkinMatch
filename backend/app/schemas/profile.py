from typing import Literal
from pydantic import BaseModel, Field, field_validator

class ProfileResponse(BaseModel):
    status: str
    message: str | None = None
    data: dict

class UpdateProfileRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    skin_type: str  # "normal" | "kering" | "berminyak" | "sensitif"
    age_range: Literal["18-24", "25-34", "35-44", "45+"] | None = None
    biological_sex: Literal["FEMALE", "MALE"] | None = None

    @field_validator("skin_type", mode="before")
    @classmethod
    def normalize_skin_type(cls, v):
        if isinstance(v, str):
            return v.strip().lower()
        return v
