from typing import Literal

from pydantic import BaseModel, Field

class ProfileResponse(BaseModel):
    status: str
    message: str | None = None
    data: dict

class UpdateProfileRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    skin_type: str  # "normal" | "kering" | "berminyak" | "sensitif"
    age_range: Literal["18-24", "25-34", "35-44", "45+"] | None = None
    biological_sex: Literal["female", "male"] | None = None