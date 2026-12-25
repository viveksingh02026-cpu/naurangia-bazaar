import { ImportJobStatus } from '../types/aiListing.js';

export type TransitionActorRole = 'ai' | 'seller' | 'admin' | 'system';

const ALLOWED_TRANSITIONS: Record<ImportJobStatus, ImportJobStatus[]> = {
  UPLOADED: ['PROCESSING', 'FAILED', 'ARCHIVED'],
  PROCESSING: ['DRAFT', 'FAILED'],
  FAILED: ['PROCESSING', 'ARCHIVED'],
  DRAFT: ['SELLER_CONFIRMED', 'ARCHIVED'],
  SELLER_CONFIRMED: ['PENDING_ADMIN_REVIEW', 'DRAFT', 'ARCHIVED'],
  NEEDS_CORRECTION: ['DRAFT', 'SELLER_CONFIRMED', 'PENDING_ADMIN_REVIEW', 'ARCHIVED'],
  PENDING_ADMIN_REVIEW: ['APPROVED', 'NEEDS_CORRECTION', 'REJECTED'],
  APPROVED: ['PUBLISHED', 'NEEDS_CORRECTION', 'REJECTED'],
  PUBLISHED: ['ARCHIVED'],
  REJECTED: ['ARCHIVED'],
  ARCHIVED: [],
};

export function assertValidStateTransition(params: {
  from: ImportJobStatus;
  to: ImportJobStatus;
  actorRole: TransitionActorRole;
}): void {
  const { from, to, actorRole } = params;
  if (from === to) return;

  const allowedTargets = ALLOWED_TRANSITIONS[from] ?? [];
  if (!allowedTargets.includes(to)) {
    throw new Error(
      `Illegal state transition "${from}" -> "${to}".`,
    );
  }

  // Strict authorization invariants:
  // - AI cannot approve or publish products.
  // - Seller cannot approve, reject, request corrections, review, or publish.
  // - Only trusted backend system transitions APPROVED -> PUBLISHED.
  if (to === 'APPROVED') {
    if (actorRole !== 'admin') {
      throw new Error(
        `Forbidden transition to APPROVED by role "${actorRole}". Only authorized Admin can approve products.`,
      );
    }
  }

  if (to === 'REJECTED' || to === 'NEEDS_CORRECTION') {
    if (actorRole !== 'admin') {
      throw new Error(
        `Forbidden moderation transition to "${to}" by role "${actorRole}".`,
      );
    }
  }

  if (to === 'PUBLISHED') {
    if (actorRole !== 'system') {
      throw new Error(
        `Forbidden transition to PUBLISHED by role "${actorRole}". Only trusted backend can publish products.`,
      );
    }
  }

  if (to === 'PENDING_ADMIN_REVIEW' || to === 'SELLER_CONFIRMED') {
    if (actorRole !== 'seller' && actorRole !== 'system') {
      throw new Error(
        `Forbidden seller confirmation transition to "${to}" by role "${actorRole}".`,
      );
    }
  }
}

export function canTransition(params: {
  from: ImportJobStatus;
  to: ImportJobStatus;
  actorRole: TransitionActorRole;
}): boolean {
  try {
    assertValidStateTransition(params);
    return true;
  } catch {
    return false;
  }
}
