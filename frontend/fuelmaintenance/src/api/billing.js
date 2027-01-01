// Billing client: the customer's package, payments and history, plus the staff review queue.
// Every right is enforced by the server; the UI only hides what the user cannot use.
import { authenticatedFetch } from './auth'
import { ApiError } from './resources'

async function call(path, { method = 'GET', body, form } = {}) {
  const options = { method }
  if (form) options.body = form
  else if (body !== undefined) {
    options.headers = { 'Content-Type': 'application/json' }
    options.body = JSON.stringify(body)
  }
  const response = await authenticatedFetch(`/api/v1/billing${path}`, options)
  const data = response.status === 204 ? null : await response.json().catch(() => ({}))
  if (!response.ok) {
    const detail = typeof data?.detail === 'string'
      ? data.detail
      : Object.values(data ?? {}).flat(Infinity).find((value) => typeof value === 'string')
    throw new ApiError(detail || 'The billing request failed.', { status: response.status, code: data?.code, data })
  }
  return data
}

export const fetchBilling = () => call('/')

export function submitPayment({ plan, months, payerPhone, amountPaid, reference, note, images }) {
  const form = new FormData()
  form.set('plan', plan)
  form.set('months', String(months))
  form.set('payer_phone', payerPhone)
  form.set('amount_paid', String(amountPaid))
  form.set('reference', reference)
  if (note) form.set('note', note)
  for (const file of images) form.append('images', file)
  return call('/requests/', { method: 'POST', form })
}

export const scheduleDowngrade = () => call('/downgrade/', { method: 'POST' })
export const cancelDowngrade = () => call('/downgrade/', { method: 'DELETE' })

/** Proof images need the auth header, so they are fetched as blobs, not <img src>. */
export async function fetchProofUrl(requestId, position) {
  const response = await authenticatedFetch(`/api/v1/billing/requests/${requestId}/proofs/${position}/`)
  if (!response.ok) throw new Error('Could not load the image.')
  return URL.createObjectURL(await response.blob())
}

// Staff / platform admin
export const fetchPayments = (status = 'pending') => call(`/admin/payments/?status=${encodeURIComponent(status)}`)
export const reviewPayment = (id, decision, message = '') => call(`/admin/payments/${id}/${decision}/`, { method: 'POST', body: { message } })
export const grantPlan = (workspaceId, plan, months, note = '') =>
  call(`/admin/workspaces/${workspaceId}/grant/`, { method: 'POST', body: { plan, months, note } })

// Sales enquiries (staff)
export const fetchInquiries = (status = 'new', q = '') =>
  call(`/admin/inquiries/?status=${encodeURIComponent(status)}${q ? `&q=${encodeURIComponent(q)}` : ''}`)
export const updateInquiry = (id, fields) => call(`/admin/inquiries/${id}/`, { method: 'PATCH', body: fields })
export const replyInquiry = (id, subject, message) => call(`/admin/inquiries/${id}/reply/`, { method: 'POST', body: { subject, message } })
