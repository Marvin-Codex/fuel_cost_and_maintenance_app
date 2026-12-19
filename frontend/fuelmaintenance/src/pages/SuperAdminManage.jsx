import { useEffect, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import * as auth from '../api/auth'
import * as mapApi from '../api/map'
import { createAdmin, bulkImportVehiclePresets, deactivateAdmin, fetchAdminReference, listAdmin, updateAdmin } from '../api/access'
import Sidebar from '../components/Sidebar'
import DashboardHeader from '../components/DashboardHeader'
import { useSyncStatus } from '../hooks/useSyncStatus'
import './Dashboard.css'

const API_BASE_URL = import.meta.env.VITE_API_BASE_URL ?? (import.meta.env.DEV ? '' : 'http://localhost:8000')

function Icon({ children, size = 20 }) {
  return <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{children}</svg>
}


const SECTIONS = {
  workspaces: {
    title: 'Workspace management',
    description: 'Create, edit, and deactivate customer workspaces: their package, per-customer limits, and feature overrides.',
    singular: 'workspace',
  },
  plans: {
    title: 'Plan management',
    description: 'Maintain packages: identity, visibility, default status, limits, feature ceiling, and billing configuration.',
    singular: 'plan',
  },
  users: {
    title: 'User management',
    description: 'Manage platform accounts: credentials, contact details, status, and administrator access.',
    singular: 'user',
  },
  memberships: {
    title: 'Membership management',
    description: "Control which users belong to each workspace, their roles, vehicle scope, and status.",
    singular: 'membership',
  },
  'vehicle-presets': {
    title: 'Vehicle preset management',
    description: 'Create the vehicle definitions available for people to choose in the dashboard.',
    singular: 'vehicle preset',
  },
  roles: {
    title: 'Role management',
    description: 'Platform role templates (shared everywhere) and workspace custom roles (one workspace only). Read-only here.',
    singular: 'role',
    readOnly: true,
  },
  places: {
    title: 'Places management',
    description: 'Moderate community places: review pending places, approve/reject proposals, handle flags and reports.',
    singular: 'place',
    readOnly: true,
  },
}

/* The API path each section talks to. Workspaces use the superadmin endpoint
   (plan assignment + overrides); roles are read-only for reference. */
function apiPath(resource) {
  if (resource === 'workspaces') return 'super-workspaces'
  if (resource === 'places') return 'superadmin/places'
  return resource
}

/** JSON text helpers for the limit/override/price editors. `null` means "not set". */
function stringifyJson(value) {
  if (value === undefined || value === null) return ''
  try {
    return JSON.stringify(value, null, 2)
  } catch {
    return ''
  }
}

function parseJsonField(text, fieldName) {
  if (!String(text ?? '').trim()) return { ok: true, value: null }
  try {
    return { ok: true, value: JSON.parse(text) }
  } catch {
    return { ok: false, error: `${fieldName} must be valid JSON (or empty to leave it unchanged).` }
  }
}

/* One labeled full-width form row. */
function Field({ label, hint, children }) {
  return (
    <div className="super-admin-field">
      <span className="super-admin-field-label">{label}</span>
      {children}
      {hint && <small className="super-admin-field-hint">{hint}</small>}
    </div>
  )
}

function CheckRow({ label, hint, checked, onChange }) {
  return (
    <label className="super-admin-check">
      <input type="checkbox" checked={checked} onChange={(event) => onChange(event.target.checked)} />
      <span>{label}{hint && <small className="super-admin-field-hint">{hint}</small>}</span>
    </label>
  )
}

/** Permission code picker grouped by the backend catalog. */
function PermissionPicker({ label, hint, permissions, selected, onChange, disabled }) {
  const values = Array.isArray(selected) ? selected : []
  const groups = {}
  for (const permission of permissions) {
    const group = permission.group || 'Other'
    if (!groups[group]) groups[group] = []
    groups[group].push(permission)
  }
  const toggle = (code) => {
    if (disabled) return
    onChange(values.includes(code) ? values.filter((item) => item !== code) : [...values, code])
  }
  return (
    <div className="super-admin-field">
      <span className="super-admin-field-label">{label} <em>({values.length} selected)</em></span>
      {Object.keys(groups).length === 0 && <small className="super-admin-field-hint">Loading the permission catalog…</small>}
      <div className="super-admin-permissions">
        {Object.entries(groups).map(([group, items]) => (
          <details key={group}>
            <summary>{group} ({items.filter((item) => values.includes(item.code)).length}/{items.length})</summary>
            {items.map((item) => (
              <label key={item.code} className="super-admin-check">
                <input type="checkbox" checked={values.includes(item.code)} disabled={disabled} onChange={() => toggle(item.code)} />
                <span><code>{item.code}</code><small className="super-admin-field-hint">{item.label}</small></span>
              </label>
            ))}
          </details>
        ))}
      </div>
      {hint && <small className="super-admin-field-hint">{hint}</small>}
    </div>
  )
}

const PLAN_KINDS = ['personal', 'group', 'organization']
const VEHICLE_SCOPES = [
  ['', 'Inherit from role'],
  ['all', 'All vehicles'],
  ['assigned', 'Only assigned vehicles'],
]

function fields(resource, form, editingId, setField, refs) {
  const plans = refs.plans ?? []
  const users = refs.users ?? []
  const workspaces = refs.workspaces ?? []
  const roles = refs.roles ?? []
  const permissions = refs.permissions ?? []
  if (resource === 'plans') return <>
    <Field label="Key" hint="Stable id used by code and seeds. Renaming breaks references — prefer editing the name.">
      <input required placeholder="personal-pro" value={form.key ?? ''} onChange={(e) => setField('key', e.target.value)} disabled={Boolean(editingId && form.is_system)} />
    </Field>
    <Field label="Name" hint="What people see on the landing page and at sign-up.">
      <input required placeholder="Personal Pro" value={form.name ?? ''} onChange={(e) => setField('name', e.target.value)} />
    </Field>
    <Field label="Kind">
      <select value={form.kind ?? 'personal'} onChange={(e) => setField('kind', e.target.value)}>
        {PLAN_KINDS.map((kind) => <option key={kind} value={kind}>{kind}</option>)}
      </select>
    </Field>
    <Field label="Description" hint="Shown on the landing page cards and the registration picker.">
      <textarea rows={2} placeholder="One person, more vehicles." value={form.description ?? ''} onChange={(e) => setField('description', e.target.value)} />
    </Field>
    <CheckRow label="Public package" hint="Off = custom package for specific customers (hidden from sign-up)." checked={form.is_public ?? true} onChange={(value) => setField('is_public', value)} />
    <CheckRow label="Default package" hint="Given to every new signup. Only one package can be default." checked={form.is_default ?? false} onChange={(value) => setField('is_default', value)} />
    <Field label="Limits (JSON)" hint='e.g. {"vehicles": 5, "members": 3}. null = unlimited, a missing key = 0 (deny).'>
      <textarea rows={3} spellCheck={false} placeholder={'{\n  "vehicles": 5,\n  "members": 3\n}'} value={form.limits ?? ''} onChange={(e) => setField('limits', e.target.value)} />
    </Field>
    <PermissionPicker label="Feature ceiling (entitlements)" hint="Nobody on this package can ever exceed these features." permissions={permissions} selected={form.entitlements} onChange={(value) => setField('entitlements', value)} />
    <Field label="Billing configuration (JSON)" hint='Reserved for billing later, e.g. {"base": 0, "per_vehicle": 5000, "included_vehicles": 1}.'>
      <textarea rows={3} spellCheck={false} placeholder={'{\n  "base": 0,\n  "per_vehicle": 5000,\n  "included_vehicles": 1\n}'} value={form.price_config ?? ''} onChange={(e) => setField('price_config', e.target.value)} />
    </Field>
    {Boolean(editingId && form.is_system) && <p className="super-admin-field-hint">Seeded default package: the key is locked, but every other field stays editable. Deactivate instead of deleting.</p>}
  </>
  if (resource === 'users') return <>
    <Field label="Username">
      <input required placeholder="jane.doe" value={form.username ?? ''} onChange={(e) => setField('username', e.target.value)} />
    </Field>
    <Field label="Email">
      <input type="email" placeholder="you@example.com" value={form.email ?? ''} onChange={(e) => setField('email', e.target.value)} />
    </Field>
    <Field label="First name">
      <input placeholder="Jane" value={form.first_name ?? ''} onChange={(e) => setField('first_name', e.target.value)} />
    </Field>
    <Field label="Last name">
      <input placeholder="Doe" value={form.last_name ?? ''} onChange={(e) => setField('last_name', e.target.value)} />
    </Field>
    <Field label={editingId ? 'New password (blank keeps current)' : 'Password'} hint="Min 8 characters. Blank on edit keeps the current credential.">
      <input placeholder={editingId ? 'New password (optional)' : 'Password'} type="password" required={!editingId} minLength={8} value={form.password ?? ''} onChange={(e) => setField('password', e.target.value)} />
    </Field>
    <CheckRow label="Staff (Django admin access)" checked={form.is_staff ?? false} onChange={(value) => setField('is_staff', value)} />
    <CheckRow label="Superuser (platform admin)" hint="Grants the whole superadmin console. Handle with care." checked={form.is_superuser ?? false} onChange={(value) => setField('is_superuser', value)} />
  </>
  if (resource === 'vehicle-presets') return <>
    <Field label="Category">
      <select value={form.category ?? 'car'} onChange={(e) => setField('category', e.target.value)}>
        <option value="car">Car</option>
        <option value="bike">Motorcycle/Bike</option>
        <option value="scooter">Scooter/Moped</option>
        <option value="atv">ATV/Quad</option>
        <option value="truck">Truck/Lorry</option>
        <option value="bus">Bus</option>
        <option value="tricycle">Tricycle/Tuk-Tuk</option>
        <option value="other">Other</option>
      </select>
    </Field>
    <Field label="Preset name">
      <input required placeholder={['bike','scooter','atv'].includes(form.category) ? 'Honda CB125F / Yamaha NMAX' : 'Toyota Premio 2018'} value={form.name ?? ''} onChange={(e) => setField('name', e.target.value)} />
    </Field>
    <Field label="Make">
      <input required placeholder={['bike','scooter','atv'].includes(form.category) ? 'Honda' : 'Toyota'} value={form.make ?? ''} onChange={(e) => setField('make', e.target.value)} />
    </Field>
    <Field label="Model">
      <input required placeholder={['bike','scooter','atv'].includes(form.category) ? 'CB125F' : 'Premio'} value={form.model ?? ''} onChange={(e) => setField('model', e.target.value)} />
    </Field>
    <Field label="Year">
      <input type="number" min="1900" max="2100" placeholder="2018" value={form.year ?? ''} onChange={(e) => setField('year', e.target.value || null)} />
    </Field>
    {(form.category === 'car' || form.category === 'truck' || form.category === 'bus') && (
      <>
        <Field label="Body type/Style">
          <select value={form.body_type ?? ''} onChange={(e) => setField('body_type', e.target.value)}>
            <option value="">—</option>
            {['sedan','hatchback','suv','crossover','wagon','pickup','van','coupe','convertible','bus','other'].map(v=><option key={v} value={v}>{v.replace(/_/g,' ').toUpperCase()}</option>)}
          </select>
        </Field>
        <Field label="Doors">
          <input type="number" min="1" placeholder="4" value={form.doors ?? ''} onChange={(e) => setField('doors', e.target.value || null)} />
        </Field>
        <Field label="Seats">
          <input type="number" min="1" placeholder="5" value={form.seats ?? ''} onChange={(e) => setField('seats', e.target.value || null)} />
        </Field>
        <Field label="Drive Type">
          <select value={form.drive_type ?? ''} onChange={(e) => setField('drive_type', e.target.value)}><option value="">—</option><option value="fwd">FWD</option><option value="rwd">RWD</option><option value="awd">AWD</option><option value="4wd">4WD</option><option value="other">Other</option></select>
        </Field>
        <Field label="Curb weight (kg)">
          <input type="number" min="0" step="0.01" placeholder="1300" value={form.curb_weight_kg ?? ''} onChange={(e) => setField('curb_weight_kg', e.target.value || null)} />
        </Field>
        <Field label="Gross weight (kg)">
          <input type="number" min="0" step="0.01" placeholder="1700" value={form.gross_weight_kg ?? ''} onChange={(e) => setField('gross_weight_kg', e.target.value || null)} />
        </Field>
      </>
    )}
    {(form.category === 'bike' || form.category === 'scooter' || form.category === 'atv' || form.category === 'tricycle') && (
      <>
        <Field label="Body type/Style">
          <select value={form.body_type ?? ''} onChange={(e) => setField('body_type', e.target.value)}>
            <option value="">—</option>
            {['naked','sport','cruiser','touring','adventure','dual_sport','scooter','commuter','offroad','other'].map(v=><option key={v} value={v}>{v.replace(/_/g,' ').toUpperCase()}</option>)}
          </select>
        </Field>
        <Field label="Stroke">
          <select value={form.stroke ?? ''} onChange={(e) => setField('stroke', e.target.value)}><option value="">—</option><option value="2_stroke">2-Stroke</option><option value="4_stroke">4-Stroke</option><option value="electric">Electric</option><option value="other">Other</option></select>
        </Field>
        <Field label="Cooling System">
          <select value={form.cooling_system ?? ''} onChange={(e) => setField('cooling_system', e.target.value)}><option value="">—</option><option value="air">Air Cooled</option><option value="oil">Oil Cooled</option><option value="liquid">Liquid Cooled</option><option value="air_oil">Air/Oil Cooled</option><option value="other">Other</option></select>
        </Field>
        <Field label="Final Drive">
          <select value={form.drive_system ?? ''} onChange={(e) => setField('drive_system', e.target.value)}><option value="">—</option><option value="chain">Chain Drive</option><option value="belt">Belt Drive</option><option value="shaft">Shaft Drive</option><option value="other">Other</option></select>
        </Field>
        <Field label="Wheelbase (mm)">
          <input type="number" min="0" placeholder="1370" value={form.wheelbase_mm ?? ''} onChange={(e) => setField('wheelbase_mm', e.target.value || null)} />
        </Field>
        <Field label="Seat Height (mm)">
          <input type="number" min="0" placeholder="800" value={form.seat_height_mm ?? ''} onChange={(e) => setField('seat_height_mm', e.target.value || null)} />
        </Field>
        <Field label="Ground Clearance (mm)">
          <input type="number" min="0" placeholder="165" value={form.ground_clearance_mm ?? ''} onChange={(e) => setField('ground_clearance_mm', e.target.value || null)} />
        </Field>
        <Field label="Dry Weight (kg)">
          <input type="number" min="0" step="0.01" placeholder="120" value={form.dry_weight_kg ?? ''} onChange={(e) => setField('dry_weight_kg', e.target.value || null)} />
        </Field>
        <Field label="Wet Weight (kg)">
          <input type="number" min="0" step="0.01" placeholder="130" value={form.wet_weight_kg ?? ''} onChange={(e) => setField('wet_weight_kg', e.target.value || null)} />
        </Field>
        <Field label="Fuel Capacity (L)">
          <input type="number" min="0" step="0.01" placeholder="14" value={form.fuel_capacity_liters ?? ''} onChange={(e) => setField('fuel_capacity_liters', e.target.value || null)} />
        </Field>
      </>
    )}
    <Field label="Power (hp)">
      <input type="number" min="0" step="0.01" placeholder="140" value={form.power_hp ?? ''} onChange={(e) => setField('power_hp', e.target.value || null)} />
    </Field>
    <Field label="Power (kW)">
      <input type="number" min="0" step="0.01" placeholder="104" value={form.power_kw ?? ''} onChange={(e) => setField('power_kw', e.target.value || null)} />
    </Field>
    <Field label="Power RPM">
      <input type="number" min="0" placeholder="8500" value={form.power_rpm ?? ''} onChange={(e) => setField('power_rpm', e.target.value || null)} />
    </Field>
    <Field label="Torque (Nm)">
      <input type="number" min="0" step="0.01" placeholder="173" value={form.torque_nm ?? ''} onChange={(e) => setField('torque_nm', e.target.value || null)} />
    </Field>
    <Field label="Torque RPM">
      <input type="number" min="0" placeholder="6500" value={form.torque_rpm ?? ''} onChange={(e) => setField('torque_rpm', e.target.value || null)} />
    </Field>
    <Field label="Top speed (km/h)">
      <input type="number" min="0" step="0.01" placeholder="200" value={form.top_speed_kmh ?? ''} onChange={(e) => setField('top_speed_kmh', e.target.value || null)} />
    </Field>
    <Field label="Wheelbase (mm)">
      <input type="number" min="0" placeholder="1370" value={form.wheelbase_mm ?? ''} onChange={(e) => setField('wheelbase_mm', e.target.value || null)} />
    </Field>
    <Field label="Seat Height (mm)">
      <input type="number" min="0" placeholder="800" value={form.seat_height_mm ?? ''} onChange={(e) => setField('seat_height_mm', e.target.value || null)} />
    </Field>
    <Field label="Ground Clearance (mm)">
      <input type="number" min="0" placeholder="165" value={form.ground_clearance_mm ?? ''} onChange={(e) => setField('ground_clearance_mm', e.target.value || null)} />
    </Field>
    <Field label="Curb weight (kg)">
      <input type="number" min="0" step="0.01" placeholder="1300" value={form.curb_weight_kg ?? ''} onChange={(e) => setField('curb_weight_kg', e.target.value || null)} />
    </Field>
    <Field label="Dry Weight (kg)">
      <input type="number" min="0" step="0.01" placeholder="120" value={form.dry_weight_kg ?? ''} onChange={(e) => setField('dry_weight_kg', e.target.value || null)} />
    </Field>
    <Field label="Wet Weight (kg)">
      <input type="number" min="0" step="0.01" placeholder="130" value={form.wet_weight_kg ?? ''} onChange={(e) => setField('wet_weight_kg', e.target.value || null)} />
    </Field>
    <Field label="Gross weight (kg)">
      <input type="number" min="0" step="0.01" placeholder="1700" value={form.gross_weight_kg ?? ''} onChange={(e) => setField('gross_weight_kg', e.target.value || null)} />
    </Field>
    <Field label="Fuel Capacity (L)">
      <input type="number" min="0" step="0.01" placeholder="14" value={form.fuel_capacity_liters ?? ''} onChange={(e) => setField('fuel_capacity_liters', e.target.value || null)} />
    </Field>
    <Field label="Tank capacity (L)">
      <input type="number" min="0" step="0.01" placeholder={['bike','scooter','atv','tricycle'].includes(form.category) ? '14' : '60'} value={form.tank_capacity_liters ?? form.tank_capacity_l ?? form.fuel_capacity_liters ?? ''} onChange={(e) => { const v = e.target.value || null; setField('tank_capacity_liters', v); setField('tank_capacity_l', v); setField('fuel_capacity_liters', v) }} />
    </Field>
    <Field label="Combined (L/100 km)">
      <input type="number" min="0" step="0.01" placeholder="6.5" value={form.combined_fuel_consumption_l_100km ?? ''} onChange={(e) => setField('combined_fuel_consumption_l_100km', e.target.value || null)} />
    </Field>
    <Field label="City (L/100 km)">
      <input type="number" min="0" step="0.01" placeholder="8.0" value={form.city_fuel_consumption_l_100km ?? ''} onChange={(e) => setField('city_fuel_consumption_l_100km', e.target.value || null)} />
    </Field>
    <Field label="Highway (L/100 km)">
      <input type="number" min="0" step="0.01" placeholder="5.0" value={form.highway_fuel_consumption_l_100km ?? ''} onChange={(e) => setField('highway_fuel_consumption_l_100km', e.target.value || null)} />
    </Field>
    <Field label="Battery (kWh)">
      <input type="number" min="0" step="0.01" placeholder="50" value={form.battery_capacity_kwh ?? ''} onChange={(e) => setField('battery_capacity_kwh', e.target.value || null)} />
    </Field>
    <Field label="Electric range (km)">
      <input type="number" min="0" placeholder="350" value={form.electric_range_km ?? ''} onChange={(e) => setField('electric_range_km', e.target.value || null)} />
    </Field>
  </>
  if (resource === 'workspaces') return <>
    <Field label="Workspace name">
      <input required placeholder="Kampala Fleet Services" value={form.name ?? ''} onChange={(e) => setField('name', e.target.value)} />
    </Field>
    <Field label="Kind" hint="Only a label for the UI — behaviour comes from the package, limits, and roles.">
      <select value={form.kind ?? 'personal'} onChange={(e) => setField('kind', e.target.value)}>
        {PLAN_KINDS.map((kind) => <option key={kind} value={kind}>{kind}</option>)}
      </select>
    </Field>
    <Field label="Package (plan)" hint={editingId ? 'Reassigning the package changes limits and features immediately.' : 'Empty = default package.'}>
      <select value={form.plan ?? ''} onChange={(e) => setField('plan', e.target.value === '' ? '' : Number(e.target.value))}>
        {!editingId && <option value="">Default package</option>}
        {plans.map((plan) => <option key={plan.id} value={plan.id}>{plan.name} ({plan.key})</option>)}
      </select>
    </Field>
    <Field label="Limit overrides (JSON)" hint='Per-customer exceptions, e.g. {"vehicles": 20}. Empty = follow the package.'>
      <textarea rows={3} spellCheck={false} placeholder={'{\n  "vehicles": 20\n}'} value={form.limit_overrides ?? ''} onChange={(e) => setField('limit_overrides', e.target.value)} />
    </Field>
    <PermissionPicker label="Feature grants" hint="Extra features on top of the package ceiling." permissions={permissions} selected={form.entitlement_grants} onChange={(value) => setField('entitlement_grants', value)} />
    <PermissionPicker label="Feature revokes" hint="Features taken away even though the package includes them." permissions={permissions} selected={form.entitlement_revokes} onChange={(value) => setField('entitlement_revokes', value)} />
  </>
  if (resource === 'memberships') {
    const userQuery = (form.userSearch ?? '').toLowerCase()
    const workspaceQuery = (form.workspaceSearch ?? '').toLowerCase()
    const matchingUsers = users.filter((user) => !userQuery || `${user.username} ${user.email || ''}`.toLowerCase().includes(userQuery)).slice(0, 50)
    const matchingWorkspaces = workspaces.filter((workspace) => !workspaceQuery || `${workspace.name} ${workspace.plan_name || ''}`.toLowerCase().includes(workspaceQuery)).slice(0, 50)
    const chosenWorkspace = workspaces.find((workspace) => String(workspace.id) === String(form.workspace))
    const eligibleRoles = roles.filter((role) => !role.workspace || String(role.workspace) === String(form.workspace))
    return <>
      <Field label="Member (user)">
        {editingId
          ? <input value={users.find((user) => String(user.id) === String(form.user))?.username ?? form.user} disabled />
          : <>
            <input placeholder="Type to search users…" value={form.userSearch ?? ''} onChange={(e) => setField('userSearch', e.target.value)} />
            <select value={form.user ?? ''} onChange={(e) => setField('user', e.target.value)} size={Math.min(6, Math.max(2, matchingUsers.length))}>
              <option value="">Select a user…</option>
              {matchingUsers.map((user) => <option key={user.id} value={user.id}>{user.username}{user.email ? ` (${user.email})` : ''}</option>)}
            </select>
          </>}
      </Field>
      <Field label="Workspace">
        {editingId
          ? <input value={chosenWorkspace ? `${chosenWorkspace.name} (${chosenWorkspace.plan_name ?? ''})` : form.workspace} disabled />
          : <>
            <input placeholder="Type to search workspaces…" value={form.workspaceSearch ?? ''} onChange={(e) => setField('workspaceSearch', e.target.value)} />
            <select value={form.workspace ?? ''} onChange={(e) => { setField('workspace', e.target.value); setField('role', '') }} size={Math.min(6, Math.max(2, matchingWorkspaces.length))}>
              <option value="">Select a workspace…</option>
              {matchingWorkspaces.map((workspace) => <option key={workspace.id} value={workspace.id}>{workspace.name} ({workspace.plan_name ?? 'no package'})</option>)}
            </select>
          </>}
      </Field>
      <Field label="Role" hint="Template roles work anywhere; custom roles only inside their own workspace.">
        <select value={form.role ?? ''} onChange={(e) => setField('role', e.target.value === '' ? '' : Number(e.target.value))} required={!editingId}>
          <option value="">Select a role…</option>
          {eligibleRoles.map((role) => (
            <option key={role.id} value={role.id}>
              {role.name}{role.workspace ? ' (custom)' : ' (template)'}
            </option>
          ))}
        </select>
      </Field>
      <Field label="Vehicle scope" hint="Blank = inherit the role's default scope.">
        <select value={form.vehicle_scope ?? ''} onChange={(e) => setField('vehicle_scope', e.target.value)}>
          {VEHICLE_SCOPES.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select>
      </Field>
    </>
  }
  if (resource === 'roles') return <>
    <Field label="Key"><input value={form.key ?? ''} disabled /></Field>
    <Field label="Name"><input value={form.name ?? ''} disabled /></Field>
    <Field label="Scope"><input value={form.workspace ? 'Custom (one workspace)' : 'Template (every workspace)'} disabled /></Field>
    <PermissionPicker label="Permissions" permissions={permissions} selected={form.permissions} onChange={() => {}} disabled />
  </>
  if (resource === 'places') return <>
    <Field label="Name"><input value={form.name ?? ''} disabled /></Field>
    <Field label="Category"><input value={form.category?.name ?? form.category_id ?? ''} disabled /></Field>
    <Field label="Status">
      <select value={form.status ?? 'pending'} onChange={(e) => setField('status', e.target.value)} disabled={SECTIONS.places.readOnly}>
        <option value="pending">Pending</option>
        <option value="approved">Approved</option>
        <option value="hidden">Hidden</option>
      </select>
    </Field>
    <Field label="Verified"><input type="checkbox" checked={form.verified ?? false} onChange={(e) => setField('verified', e.target.checked)} disabled={SECTIONS.places.readOnly} /></Field>
    <Field label="Created by"><input value={form.created_by?.username ?? form.created_by ?? ''} disabled /></Field>
    <Field label="Created at"><input value={form.created_at ?? ''} disabled /></Field>
  </>
  return null
}


/** Build the API payload. Returns { ok, payload } or { ok: false, error }. */
function buildPayload(resource, form, editingId) {
  if (resource === 'plans') {
    const limits = parseJsonField(form.limits, 'Limits')
    if (!limits.ok) return limits
    const price = parseJsonField(form.price_config, 'Billing configuration')
    if (!price.ok) return { ok: false, error: price.error }
    const payload = {
      key: (form.key ?? '').trim(), name: (form.name ?? '').trim(), kind: form.kind || 'personal',
      description: form.description ?? '', is_public: Boolean(form.is_public),
      is_default: Boolean(form.is_default), is_active: form.is_active ?? true,
      entitlements: Array.isArray(form.entitlements) ? form.entitlements : [],
    }
    if (limits.value !== null) payload.limits = limits.value
    else if (!editingId) payload.limits = {}
    if (price.value !== null) payload.price_config = price.value
    else if (!editingId) payload.price_config = {}
    return { ok: true, payload }
  }
  if (resource === 'users') {
    const payload = {
      username: (form.username ?? '').trim(), email: (form.email ?? '').trim(),
      first_name: form.first_name ?? '', last_name: form.last_name ?? '',
      is_active: form.is_active ?? true, is_staff: Boolean(form.is_staff),
      is_superuser: Boolean(form.is_superuser),
    }
    // Omit on edit so an untouched password field never resets the credential.
    if (form.password || !editingId) payload.password = form.password ?? ''
    return { ok: true, payload }
  }
  if (resource === 'workspaces') {
    const overrides = parseJsonField(form.limit_overrides, 'Limit overrides')
    if (!overrides.ok) return overrides
    const payload = {
      name: (form.name ?? '').trim(), kind: form.kind || 'personal',
      is_active: form.is_active ?? true,
      entitlement_grants: Array.isArray(form.entitlement_grants) ? form.entitlement_grants : [],
      entitlement_revokes: Array.isArray(form.entitlement_revokes) ? form.entitlement_revokes : [],
    }
    if (form.plan !== '' && form.plan !== null && form.plan !== undefined) payload.plan = form.plan
    if (overrides.value !== null) payload.limit_overrides = overrides.value
    else if (!editingId) payload.limit_overrides = {}
    return { ok: true, payload }
  }
  if (resource === 'memberships') {
    if (!form.user) return { ok: false, error: 'Pick the member (user).' }
    if (!form.workspace) return { ok: false, error: 'Pick the workspace.' }
    if (!form.role && !editingId) return { ok: false, error: 'Pick the role.' }
    const payload = {
      user: form.user, workspace: form.workspace, is_active: form.is_active ?? true,
      vehicle_scope: form.vehicle_scope || '',
    }
    if (form.role) payload.role = form.role
    return { ok: true, payload }
  }
  // Strip read-only/display leftovers the rows carry (id, timestamps, *_name).
  const payload = { ...form }
  for (const key of ['id', 'created_at', 'updated_at', 'plan_name', 'username', 'workspace_name', 'role_name']) delete payload[key]
  return { ok: true, payload }
}

/** Prefill an edit dialog from a row; JSON objects become editable text. */
function formFromRow(resource, row) {
  if (resource === 'plans') {
    return {
      key: row.key ?? '', name: row.name ?? '', kind: row.kind ?? 'personal',
      description: row.description ?? '', is_public: row.is_public ?? true,
      is_default: row.is_default ?? false, is_active: row.is_active ?? true,
      limits: stringifyJson(row.limits), entitlements: Array.isArray(row.entitlements) ? row.entitlements : [],
      price_config: stringifyJson(row.price_config), is_system: Boolean(row.is_system),
    }
  }
  if (resource === 'users') {
    return {
      username: row.username ?? '', email: row.email ?? '', first_name: row.first_name ?? '',
      last_name: row.last_name ?? '', password: '', is_active: row.is_active ?? true,
      is_staff: row.is_staff ?? false, is_superuser: row.is_superuser ?? false,
    }
  }
  if (resource === 'workspaces') {
    return {
      name: row.name ?? '', kind: row.kind ?? 'personal', plan: row.plan ?? '', is_active: row.is_active ?? true,
      limit_overrides: stringifyJson(row.limit_overrides),
      entitlement_grants: Array.isArray(row.entitlement_grants) ? row.entitlement_grants : [],
      entitlement_revokes: Array.isArray(row.entitlement_revokes) ? row.entitlement_revokes : [],
    }
  }
  if (resource === 'memberships') {
    return {
      user: row.user ?? '', userSearch: '', workspace: row.workspace ?? '', workspaceSearch: '',
      role: row.role ?? '', vehicle_scope: row.vehicle_scope ?? '', is_active: row.is_active ?? true,
    }
  }
  return { ...row }
}

function emptyForm(resource) {
  if (resource === 'plans') return { kind: 'personal', is_public: true, is_default: false, is_active: true, limits: '', entitlements: [], price_config: '' }
  if (resource === 'users') return { is_active: true, is_staff: false, is_superuser: false }
  if (resource === 'workspaces') return { kind: 'personal', plan: '', is_active: true, limit_overrides: '', entitlement_grants: [], entitlement_revokes: [] }
  if (resource === 'memberships') return { user: '', userSearch: '', workspace: '', workspaceSearch: '', role: '', vehicle_scope: '', is_active: true }
  if (resource === 'vehicle-presets') return { category: 'car', fuel_type: 'petrol', is_active: true }
  return { is_active: true }
}

/** One-line summary shown beside each row in the list. */
function rowDetail(resource, row) {
  if (resource === 'users') {
    const bits = [row.email, row.is_superuser ? 'superuser' : row.is_staff ? 'staff' : ''].filter(Boolean)
    return bits.join(' \u00b7 ')
  }
  if (resource === 'plans') {
    const limits = row.limits ?? {}
    const vehicles = limits.vehicles === null || limits.vehicles === undefined ? '\u221e vehicles' : `${limits.vehicles} vehicle${limits.vehicles === 1 ? '' : 's'}`
    const members = limits.members === null || limits.members === undefined ? '\u221e members' : `${limits.members} member${limits.members === 1 ? '' : 's'}`
    return `${row.kind ?? ''} \u00b7 ${vehicles} \u00b7 ${members} \u00b7 ${(row.entitlements ?? []).length} features`
  }
  if (resource === 'workspaces') return row.plan_name ?? ''
  if (resource === 'memberships') return `${row.workspace_name ?? ''} \u00b7 ${row.role_name ?? ''}`
  if (resource === 'vehicle-presets') return [row.category, row.make, row.model, row.year].filter(Boolean).join(' ')
  if (resource === 'roles') return `${row.workspace ? 'custom' : 'template'} \u00b7 ${(row.permissions ?? []).length} permissions`
  if (resource === 'places') return `${row.category?.name ?? row.category_id ?? ''} \u00b7 ${row.status ?? 'pending'}`
  return ''
}

export default function SuperAdminManage() {
  const { resource = 'workspaces' } = useParams()
  const navigate = useNavigate()
  const section = SECTIONS[resource] ?? SECTIONS.workspaces
  const { state: syncState, pending } = useSyncStatus()
  const user = auth.getStoredUser()
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false)
  const [rows, setRows] = useState([])
  const [pagination, setPagination] = useState({ count: 0, next: null, previous: null })
  const [search, setSearch] = useState('')
  const [page, setPage] = useState(1)
  const [form, setForm] = useState({})
  const [editorOpen, setEditorOpen] = useState(false)
  const [editingId, setEditingId] = useState(null)
  const [deleteId, setDeleteId] = useState(null)
  const [refs, setRefs] = useState({ plans: [], workspaces: [], users: [], roles: [], permissions: [] })
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [pendingProposals, setPendingProposals] = useState([])
  const [openFlags, setOpenFlags] = useState([])

  useEffect(() => {
    if (!SECTIONS[resource]) { navigate('/super-admin/workspaces', { replace: true }); return undefined }
    if (!auth.getStoredUser()?.is_superuser) { navigate('/dashboard', { replace: true }); return undefined }
    let mounted = true
    setLoading(true)
    listAdmin(apiPath(resource), { page, search: search || undefined }).then((data) => {
      if (mounted) {
        if (resource === 'places') {
          // Places endpoint returns { places: { results, count, ... }, pending_proposals, open_flags }
          setRows(data.places?.results ?? [])
          setPagination({ count: data.places?.count ?? 0, next: data.places?.next, previous: data.places?.previous })
          setPendingProposals(data.pending_proposals ?? [])
          setOpenFlags(data.open_flags ?? [])
        } else if (Array.isArray(data)) {
          setRows(data)
          setPagination({ count: data.length, next: null, previous: null })
        } else {
          setRows(data.results ?? [])
          setPagination({ count: data.count ?? 0, next: data.next, previous: data.previous })
        }
      }
    }).catch((e) => { if (mounted) setError(e.message) }).finally(() => {
      if (mounted) setLoading(false)
    })
    return () => { mounted = false }
  }, [navigate, resource, page, search])
  /* Reference data for the pickers (plans, users, workspaces, roles, catalog). */
  useEffect(() => {
    let mounted = true
    fetchAdminReference()
      .then((data) => { if (mounted) setRefs(data) })
      .catch(() => { if (mounted) setRefs({ plans: [], workspaces: [], users: [], roles: [], permissions: [] }) })
    return () => { mounted = false }
  }, [])

  const setField = (name, value) => setForm((current) => ({ ...current, [name]: value }))
  async function submit(event) {
    event.preventDefault(); setLoading(true); setError(null)
    const built = buildPayload(resource, form, editingId)
    if (!built.ok) { setError(built.error); setLoading(false); return }
    const endpoint = apiPath(resource)
    try {
      const saved = editingId ? await updateAdmin(endpoint, editingId, built.payload) : await createAdmin(endpoint, built.payload)
      setRows((current) => editingId ? current.map((row) => row.id === saved.id ? saved : row) : [...current, saved])
      closeEditor()
    } catch (e) { setError(e.message) } finally { setLoading(false) }
  }
  async function deactivate(id) {
    setLoading(true); setError(null)
    try { await deactivateAdmin(apiPath(resource), id); setRows((current) => current.map((row) => row.id === id ? { ...row, is_active: false } : row)); setDeleteId(null) }
    catch (e) { setError(e.message) } finally { setLoading(false) }
  }
  async function moderatePlace(placeId, action) {
    setLoading(true); setError(null)
    try {
      await mapApi.moderatePlace(placeId, action)
      // Refresh data
      const data = await listAdmin(apiPath(resource), { page, search: search || undefined })
      setRows(data.places?.results ?? [])
    } catch (e) { setError(e.message) } finally { setLoading(false) }
  }
  async function moderateProposal(proposalId, action) {
    setLoading(true); setError(null)
    try {
      await mapApi.moderateProposal(proposalId, action)
      // Refresh data
      const data = await listAdmin(apiPath(resource), { page, search: search || undefined })
      setPendingProposals(data.pending_proposals ?? [])
    } catch (e) { setError(e.message) } finally { setLoading(false) }
  }
  async function moderateFlag(flagId, action) {
    setLoading(true); setError(null)
    try {
      await mapApi.moderateFlag(flagId, action)
      // Refresh data
      const data = await listAdmin(apiPath(resource), { page, search: search || undefined })
      setOpenFlags(data.open_flags ?? [])
    } catch (e) { setError(e.message) } finally { setLoading(false) }
  }
  function openCreate() { setEditingId(null); setForm(emptyForm(resource)); setEditorOpen(true) }
  function openEdit(row) { setEditingId(row.id); setForm(formFromRow(resource, row)); setEditorOpen(true) }
  function closeEditor() { setEditorOpen(false); setEditingId(null); setForm({}) }
  function signOut() { auth.logout(); navigate('/login') }
  const superAdminNavItems = [
    { id: 'sa-overview', label: 'OVERVIEW', icon: <Icon><rect x="3" y="3" width="7" height="7" /><rect x="14" y="3" width="7" height="7" /><rect x="3" y="14" width="7" height="7" /><rect x="14" y="14" width="7" height="7" /></Icon> },
    { id: 'sa-workspaces', label: 'WORKSPACES', icon: <Icon><path d="M3 21h18M6 21V3h12v18M9 7h.01M15 7h.01M9 11h.01M15 11h.01M9 15h.01M15 15h.01" /></Icon> },
    { id: 'sa-plans', label: 'PLANS', icon: <Icon><rect x="2" y="5" width="20" height="14" rx="2" /><path d="M2 10h20" /></Icon> },
    { id: 'sa-users', label: 'USERS', icon: <Icon><circle cx="9" cy="8" r="3" /><path d="M3 20c.5-3.4 2.5-5 6-5s5.5 1.6 6 5M16 5c2.5.5 3.5 2 3.5 4M17 15c2.5.5 3.5 2 4 5" /></Icon> },
    { id: 'sa-memberships', label: 'MEMBERSHIPS', icon: <Icon><path d="M4 5h16v14H4zM8 9h8M8 13h5" /></Icon> },
    { id: 'sa-roles', label: 'ROLES', icon: <Icon><path d="M12 3l7 4v5c0 4-3 7-7 9-4-2-7-5-7-9V7z" /></Icon> },
    { id: 'sa-vehicle-presets', label: 'VEHICLE PRESETS', icon: <Icon><path d="M3 16v-3l2-5h14l2 5v3M5 16v2M19 16v2M6 13h12" /><circle cx="6" cy="16" r="1.5" /><circle cx="18" cy="16" r="1.5" /></Icon> },
    { id: 'sa-places', label: 'PLACES', icon: <Icon><path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0z" /><circle cx="12" cy="10" r="3" /></Icon> },
    { id: 'sa-moderation', label: 'MODERATION', icon: <Icon><path d="M9 12l2 2 4-4M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z" /><path d="M9 12h6" /></Icon> },
    { id: 'sa-hazards', label: 'HAZARDS', icon: <Icon><path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z" /><line x1="12" y1="9" x2="12" y2="13" /><line x1="12" y1="17" x2="12.01" y2="17" /></Icon> },
    { id: 'sa-trust', label: 'TRUST', icon: <Icon><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z" /></Icon> },
  ]
  const activeNav = resource === 'workspaces' ? 'sa-workspaces' : resource === 'overview' ? 'sa-overview' : resource === 'moderation' ? 'sa-moderation' : resource === 'hazards' ? 'sa-hazards' : resource === 'trust' ? 'sa-trust' : `sa-${resource}`
  function handleNav(id) {
    if (id === 'sa-overview') navigate('/super-admin')
    else if (id === 'sa-moderation') navigate('/moderation')
    else if (id === 'sa-hazards') navigate('/hazards')
    else if (id === 'sa-trust') navigate('/trust')
    else navigate(`/super-admin/${id.replace('sa-', '')}`)
    setPage(1)
    setSearch('')
  }

  return (
    <main className={`dashboard-shell super-admin-shell${sidebarCollapsed ? ' sidebar-collapsed' : ''}`}>
      <DashboardHeader
        subtitle="SUPER ADMIN"
        syncState={syncState}
        pending={pending}
        profileName={user?.username ?? 'Platform Admin'}
        roleLabel="Super Admin"
        profilePath="/super-admin"
        onSignOut={signOut}
      />
      <Sidebar items={superAdminNavItems} activeTab={activeNav} onTabChange={handleNav} collapsed={sidebarCollapsed} onCollapsedChange={setSidebarCollapsed} title="PLATFORM" subtitle="Super Admin" ariaLabel="Platform sections" footer={<div className="sidebar-footer-copy"><small>ACCESS LEVEL</small><strong>SUPER ADMIN</strong></div>} />
      <section className="dashboard-content super-admin-content super-admin-page-content">
        <Link className="super-admin-back-link" to="/super-admin">← Platform overview</Link>
        <div className="super-admin-hero"><div><p className="eyebrow">SUPER ADMIN / {resource.toUpperCase()}</p><h1>{section.title}</h1><p className="super-admin-section-description">{section.description}</p></div><span className="live-pill"><i /> PROTECTED</span></div>
        {error && <div className="dashboard-notice" role="alert">{error}</div>}
        <section className="panel super-admin-panel super-admin-manager">
          <div className="panel-title"><h2>All {resource}</h2><b>{pagination.count || rows.length} RECORDS</b></div>
          {!section.readOnly && (
            <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 12 }}>
              {resource === 'vehicle-presets' && (
                <button className="super-admin-create-button" type="button" onClick={async () => {
                  if (!window.confirm('Import vehicle presets from docs/vehicle_dataset.csv?')) return
                  try {
                    const res = await bulkImportVehiclePresets()
                    alert(res?.detail || 'Import completed')
                    window.location.reload()
                  } catch (e) {
                    alert(e.message)
                  }
                }}>BULK IMPORT FROM CSV</button>
              )}
              <button className="super-admin-create-button" type="button" onClick={openCreate}>+ Add {section.singular}</button>
            </div>
          )}
          {resource === 'vehicle-presets' && (
            <div style={{ marginBottom: 12 }}>
              <input
                placeholder="Search make, model, year..."
                value={search}
                onChange={(e) => { setSearch(e.target.value); setPage(1) }}
                style={{ width: '100%', maxWidth: 320, padding: '8px 10px', borderRadius: 6 }}
              />
            </div>
          )}
          <div className="super-admin-list">
            {rows.length ? rows.map((row) => {
              const title = row.name ?? row.username ?? row.workspace_name ?? row.key ?? row.id
              const detail = rowDetail(resource, row)
              if (resource === 'places') {
                const isPending = row.status === 'pending'
                return (
                  <div key={row.id} className={row.is_active === false ? 'is-inactive' : ''}>
                    <span>{title}<small>{detail}</small></span>
                    <strong>
                      {isPending ? (
                        <>
                          <button type="button" onClick={() => moderatePlace(row.id, 'approve')}>Approve</button>
                          <button type="button" onClick={() => moderatePlace(row.id, 'reject')}>Reject</button>
                        </>
                      ) : (
                        <>
                          <button type="button" onClick={() => openEdit(row)}>{section.readOnly ? 'View' : 'Edit'}</button>
                          {!section.readOnly && <button type="button" onClick={() => setDeleteId(row.id)}>Delete</button>}
                        </>
                      )}
                    </strong>
                  </div>
                )
              }
              return <div key={row.id} className={row.is_active === false ? 'is-inactive' : ''}><span>{title}<small>{detail}</small></span><strong>{row.is_active === false ? 'Inactive' : <><button type="button" onClick={() => openEdit(row)}>{section.readOnly ? 'View' : 'Edit'}</button>{!section.readOnly && <button type="button" onClick={() => setDeleteId(row.id)}>Delete</button>}</>}</strong></div>
            }) : <p className="super-admin-empty">{loading ? 'Loading records…' : 'No records found.'}</p>}
          </div>
          {resource === 'places' && (
            <div className="super-admin-places-moderation">
              <div className="super-admin-moderation-links">
                <a href="/moderation" className="super-admin-moderation-link">Open Full Moderation Queue →</a>
              </div>
              <h3>Pending Proposals</h3>
              {pendingProposals.length ? pendingProposals.map((p) => (
                <div key={p.id} className="super-admin-proposal-item">
                  <span>{p.place ? 'Place' : 'Unknown'} - {Object.entries(p.changes ?? {}).map(([k, v]) => `${k}: ${v}`).join(', ')}</span>
                  <div>
                    <button type="button" onClick={() => moderateProposal(p.id, 'approve')}>Approve</button>
                    <button type="button" onClick={() => moderateProposal(p.id, 'reject')}>Reject</button>
                  </div>
                </div>
              )) : <p>No pending proposals</p>}
              <h3>Open Flags</h3>
              {openFlags.length ? openFlags.map((f) => (
                <div key={f.id} className="super-admin-flag-item">
                  <span>{f.target_type} ({f.target_id}) - {f.reason}: {f.note}</span>
                  <div>
                    <button type="button" onClick={() => moderateFlag(f.id, 'confirm')}>Confirm</button>
                    <button type="button" onClick={() => moderateFlag(f.id, 'dismiss')}>Dismiss</button>
                  </div>
                </div>
              )) : <p>No open flags</p>}
            </div>
          )}
          {resource === 'vehicle-presets' && (pagination.next || pagination.previous) && (
            <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: 16 }}>
              <button type="button" disabled={!pagination.previous || loading} onClick={() => setPage(p => Math.max(1, p-1))}>Previous</button>
              <span>Page {page}</span>
              <button type="button" disabled={!pagination.next || loading} onClick={() => setPage(p => p+1)}>Next</button>
            </div>
          )}
        </section>
      </section>

      {editorOpen && <div className="super-admin-dialog-backdrop" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) closeEditor() }}>
        <section className="super-admin-dialog" role="dialog" aria-modal="true" aria-labelledby="editor-title">
          <div className="panel-title"><h2 id="editor-title">{editingId ? (section.readOnly ? 'View role' : 'Edit record') : `Add ${section.singular}`}</h2><button type="button" onClick={closeEditor} aria-label="Close">×</button></div>
          <form className="super-admin-form" onSubmit={submit}>
            {fields(resource, form, editingId, setField, refs)}
            {section.readOnly
              ? <div className="super-admin-dialog-actions"><button type="button" onClick={closeEditor}>Close</button></div>
              : <>
                <CheckRow label="Active" hint={resource === 'plans' ? 'Inactive packages disappear from sign-up and the landing page.' : undefined} checked={form.is_active ?? true} onChange={(value) => setField('is_active', value)} />
                <div className="super-admin-dialog-actions"><button type="button" onClick={closeEditor}>Cancel</button><button type="submit" disabled={loading}>{editingId ? 'Save changes' : 'Create'}</button></div>
              </>}
          </form>
        </section>
      </div>}

      {deleteId !== null && <div className="super-admin-dialog-backdrop" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) setDeleteId(null) }}>
        <section className="super-admin-dialog" role="dialog" aria-modal="true" aria-labelledby="delete-title">
          <div className="panel-title"><h2 id="delete-title">Delete record?</h2><button type="button" onClick={() => setDeleteId(null)} aria-label="Close">×</button></div>
          <p>This will deactivate the selected {section.singular}. This action can affect access immediately.</p>
          <div className="super-admin-dialog-actions"><button type="button" onClick={() => setDeleteId(null)}>Cancel</button><button className="danger-button" type="button" disabled={loading} onClick={() => deactivate(deleteId)}>Delete</button></div>
        </section>
      </div>}
    </main>
  )
}
