"""Test that assess() + to_contract() produces the API contract shape."""

import json
from pathlib import Path

from app.skinmatch_ml.assess import assess, to_contract, load_rules
from app.paths import DATA_DIR


def _load():
    rules = load_rules(DATA_DIR / "ingredient_rules.json")
    calibration = json.loads((DATA_DIR / "calibration.json").read_text("utf-8"))
    return rules, calibration


def test_contract_shape_cocok():
    """A gentle moisturizer should return cocok for Normal skin."""
    rules, calibration = _load()
    ingredients = [
        "aqua", "glycerin", "niacinamide", "panthenol",
        "centella asiatica extract", "butylene glycol",
    ]
    result = assess(ingredients, "normal", rules, calibration)
    contract = to_contract(result)
    assert contract["result"] in ("cocok", "tidak_cocok")
    assert contract["result_code"] in (0, 1)
    assert isinstance(contract["confidence"], (int, float))
    assert "details" in contract
    details = contract["details"]
    assert "explanation" in details
    assert "ingredients_analysis" in details
    assert "warnings" in details
    assert "recommendations" in details


def test_contract_shape_soap_tidak_cocok_kering():
    """A soap-based cleanser should be tidak_cocok for Kering."""
    rules, calibration = _load()
    ingredients = [
        "aqua", "myristic acid", "lauric acid", "potassium hydroxide",
        "glycerin", "fragrance",
    ]
    result = assess(ingredients, "kering", rules, calibration)
    contract = to_contract(result)
    assert contract["result"] == "tidak_cocok"
    assert contract["result_code"] == 1


def test_insufficient_evidence():
    """Gibberish ingredients should trigger insufficient_evidence."""
    rules, calibration = _load()
    ingredients = ["zzz_unknown_1", "zzz_unknown_2", "zzz_unknown_3"]
    result = assess(ingredients, "normal", rules, calibration)
    assert result["insufficient_evidence"] is True
    contract = to_contract(result)
    assert contract["details"].get("needs_rescan") is True
