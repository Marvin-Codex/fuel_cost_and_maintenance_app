"""Every permission the code can enforce. This file is the single source of truth.

Rows in the Permission table are synced from here (see defaults.sync_permissions).
You cannot invent a permission in the admin: if code never checks it, it does nothing.
To add a feature: add its code here, check it in the view, run `migrate` (or seed_defaults).
"""

PERMISSIONS = {}

for _res, _noun in [
    ("vehicles", "vehicles"),
    ("fuel", "fuel records"),
    ("trips", "trips"),
    ("maintenance", "maintenance records"),
]:
    for _act in ("view", "add", "edit", "delete"):
        PERMISSIONS[f"{_res}.{_act}"] = (_noun.capitalize(), f"{_act.capitalize()} {_noun}")

PERMISSIONS.update(
    {
        "analytics.view": ("Analytics", "View dashboard and charts"),
        "analytics.export": ("Analytics", "Export reports"),
        "predictions.use": ("Intelligence", "Use fuel cost / consumption predictions"),
        "telemetry.manage": ("Telemetry", "Register and revoke vehicle gateways"),
        "servicecentres.view": ("Service centres", "Find service centres"),
        "members.view": ("People", "See who is in the workspace"),
        "members.invite": ("People", "Invite people"),
        "members.manage": ("People", "Change roles and remove people"),
        "roles.manage": ("People", "Create custom roles in this workspace"),
        "workspace.manage": ("Workspace", "Rename and configure the workspace"),
        "billing.manage": ("Workspace", "See and change the package / billing"),
        "audit.view": ("Workspace", "View the activity log"),
        # Community Map / Places permissions
        "places.view": ("Places", "View places on the community map"),
        "places.add": ("Places", "Add new places to the community map"),
        "places.edit": ("Places", "Edit existing places"),
        "places.delete": ("Places", "Delete places"),
        "places.review.add": ("Places", "Write reviews for places"),
        "places.review.edit": ("Places", "Edit own reviews"),
        "places.review.delete": ("Places", "Delete reviews"),
        "places.review.vote": ("Places", "Vote on review helpfulness"),
        "places.price.add": ("Places", "Report fuel prices"),
        "places.flag.add": ("Places", "Flag content for moderation"),
        "places.flag.vote": ("Places", "Vote on flags"),
        "places.proposal.add": ("Places", "Suggest edits to places"),
        "places.proposal.moderate": ("Places", "Moderate place edit proposals"),
        "places.flag.moderate": ("Places", "Moderate flags"),
        # Hazard Reports
        "places.report.add": ("Places", "Submit hazard reports"),
        "places.report.view": ("Places", "View hazard reports"),
        "places.report.moderate": ("Places", "Moderate hazard reports"),
        # User Trust
        "places.trust.view": ("Places", "View user trust levels"),
        "places.trust.manage": ("Places", "Manage user trust levels"),
    }
)

ALL_CODES = frozenset(PERMISSIONS)
