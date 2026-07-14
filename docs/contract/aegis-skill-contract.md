# Aegis — Skill Contract

Platform-contract skills called by `aegis` persona workers. Every platform must implement all **Required** skills under `lib/platforms/<platform>/skills/contract/<name>/SKILL.md`.

---

## bootstrap-worker

| Skill | Required |
|---|---|
| `aegis-create-project-scaffold` | Yes |

Implemented platforms: `flutter`. A platform without this contract skill cannot be bootstrapped — `aegis-bootstrap-project` rejects it at intake.
