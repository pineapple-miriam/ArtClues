import { Artwork, Clue } from './Catalog';

export interface Attempt {
  id: number;
  clueId: string;
  choice: number;
  x: number;
  y: number;
  hints: number;
  score: number;
  updated: number;
}

export const IN_PROGRESS: number = -1;
export const NOTE_LIMIT: number = 120;

export function blankAttempt(clueId: string): Attempt {
  return { id: 0, clueId: clueId, choice: 0, x: -1, y: -1, hints: 0, score: IN_PROGRESS, updated: 0 };
}

export function choose(attempt: Attempt, work: Artwork): void {
  if (attempt.choice !== work.id) {
    attempt.choice = work.id;
    attempt.x = -1;
    attempt.y = -1;
  }
}

export function canSubmit(clue: Clue, attempt: Attempt): boolean {
  return attempt.clueId === clue.id && attempt.score === IN_PROGRESS &&
    clue.choices.some((work: Artwork) => work.id === attempt.choice) &&
    attempt.x >= 0 && attempt.x <= 1 && attempt.y >= 0 && attempt.y <= 1 &&
    Number.isInteger(attempt.hints) && attempt.hints >= 0 && attempt.hints <= 2;
}

export function inTarget(clue: Clue, x: number, y: number): boolean {
  const dx = (x - clue.centerX) / clue.radiusX;
  const dy = (y - clue.centerY) / clue.radiusY;
  // 边界也算命中，容纳归一化计算带来的浮点舍入误差。
  return dx * dx + dy * dy <= 1 + 1e-9;
}

export interface Points {
  picture: number;
  position: number;
  penalty: number;
  total: number;
}

export function pointsFor(clue: Clue, attempt: Attempt): Points {
  const picture = attempt.choice === clue.answer.id ? 60 : 0;
  const position = picture > 0 && inTarget(clue, attempt.x, attempt.y) ? 40 : 0;
  const penalty = attempt.hints * 10;
  return { picture: picture, position: position, penalty: penalty, total: Math.max(0, picture + position - penalty) };
}

export interface Crop {
  left: number;
  top: number;
  width: number;
  height: number;
}

// 视窗保持固定比例。靠近边缘时将取景框往画内移，避免泄露空白边。
export function cropFor(clue: Clue, hints: number, ratio: number): Crop {
  const heights: number[] = [0.14, 0.29, 0.52];
  const height = Math.min(heights[hints], clue.answer.ratio / ratio);
  const width = height * ratio / clue.answer.ratio;
  return {
    left: Math.max(0, Math.min(clue.centerX - width / 2, 1 - width)),
    top: Math.max(0, Math.min(clue.centerY - height / 2, 1 - height)),
    width: width, height: height
  };
}

export function countCharacters(value: string): number {
  return Array.from(value).length;
}
