export type ReviewMode = 'standard' | 'sprint' | 'light';

export interface SchedulerWord {
  id: string;
  word: string;
  phonetic?: string;
  definition: string;
  example?: string;
}

export interface StudyRecordLite {
  wordId: string;
  date: string;
  result: 'correct' | 'wrong';
  timeSpent: number;
}

export interface MemoryState {
  wordId: string;
  reviewCount: number;
  stage: number;
  correctCount: number;
  wrongCount: number;
  avgTimeSpent: number;
  lastReviewAt: Date | null;
  nextReviewAt: Date | null;
}

export interface PlanItem {
  wordId: string;
  type: 'new' | 'review';
  priority: number;
  dueAt: Date | null;
}

export interface SchedulerConfig {
  dailyGoal: number;
  mode: ReviewMode;
  now?: Date;
}

export interface DailyPlanResult {
  items: PlanItem[];
  reviewDueCount: number;
  selectedReviewCount: number;
  selectedNewCount: number;
}

class ModeSettings {
  intervalsMinutes: number[];
  newWordRatio: number;
  wrongBackStep: number;
  slowAnswerThreshold: number;

  constructor() {
    this.intervalsMinutes = [];
    this.newWordRatio = 0;
    this.wrongBackStep = 1;
    this.slowAnswerThreshold = 12;
  }
}

class MemoryStateModel implements MemoryState {
  wordId: string = '';
  reviewCount: number = 0;
  stage: number = 0;
  correctCount: number = 0;
  wrongCount: number = 0;
  avgTimeSpent: number = 0;
  lastReviewAt: Date | null = null;
  nextReviewAt: Date | null = null;
}

class PlanItemModel implements PlanItem {
  wordId: string = '';
  type: 'new' | 'review' = 'new';
  priority: number = 0;
  dueAt: Date | null = null;
}

class DailyPlanResultModel implements DailyPlanResult {
  items: PlanItem[] = [];
  reviewDueCount: number = 0;
  selectedReviewCount: number = 0;
  selectedNewCount: number = 0;
}

function getModeSettings(mode: ReviewMode): ModeSettings {
  const settings = new ModeSettings();
  if (mode === 'sprint') {
    settings.intervalsMinutes = [3, 10, 60, 240, 720, 2160];
    settings.newWordRatio = 0.55;
    settings.wrongBackStep = 1;
    settings.slowAnswerThreshold = 10;
    return settings;
  }
  if (mode === 'light') {
    settings.intervalsMinutes = [10, 30, 120, 480, 1440, 4320];
    settings.newWordRatio = 0.3;
    settings.wrongBackStep = 1;
    settings.slowAnswerThreshold = 15;
    return settings;
  }
  settings.intervalsMinutes = [5, 15, 60, 240, 720, 2880];
  settings.newWordRatio = 0.4;
  settings.wrongBackStep = 1;
  settings.slowAnswerThreshold = 12;
  return settings;
}

function parseRecordTime(input: string): Date {
  return new Date(input.replace(' ', 'T'));
}

function clampGoal(goal: number): number {
  if (!Number.isFinite(goal)) {
    return 20;
  }
  if (goal < 5) {
    return 5;
  }
  if (goal > 200) {
    return 200;
  }
  return Math.round(goal);
}

function applyAttempt(
  state: MemoryState,
  attempt: StudyRecordLite,
  modeSettings: ModeSettings,
  now: Date
): MemoryState {
  const nextState = new MemoryStateModel();
  nextState.wordId = state.wordId;
  nextState.reviewCount = state.reviewCount + 1;
  nextState.stage = state.stage;
  nextState.correctCount = state.correctCount;
  nextState.wrongCount = state.wrongCount;
  nextState.avgTimeSpent = state.reviewCount === 0
    ? attempt.timeSpent
    : (state.avgTimeSpent * state.reviewCount + attempt.timeSpent) / (state.reviewCount + 1);
  nextState.lastReviewAt = parseRecordTime(attempt.date);
  nextState.nextReviewAt = state.nextReviewAt;

  const maxStage = modeSettings.intervalsMinutes.length - 1;
  const isSlowCorrect = attempt.result === 'correct' && attempt.timeSpent > modeSettings.slowAnswerThreshold;

  if (attempt.result === 'correct') {
    nextState.correctCount = state.correctCount + 1;
    const stageGain = isSlowCorrect ? 0 : 1;
    nextState.stage = Math.min(state.stage + stageGain, maxStage);
  } else {
    nextState.wrongCount = state.wrongCount + 1;
    nextState.stage = Math.max(state.stage - modeSettings.wrongBackStep, 0);
  }

  const baseTime = nextState.lastReviewAt ?? now;
  nextState.nextReviewAt = new Date(baseTime.getTime() + modeSettings.intervalsMinutes[nextState.stage] * 60 * 1000);

  return nextState;
}

function buildInitialState(wordId: string): MemoryState {
  const state = new MemoryStateModel();
  state.wordId = wordId;
  return state;
}

export function buildMemoryMap(
  words: SchedulerWord[],
  records: StudyRecordLite[],
  mode: ReviewMode,
  now: Date = new Date()
): Map<string, MemoryState> {
  const modeSettings = getModeSettings(mode);

  const byWord = new Map<string, StudyRecordLite[]>();
  for (const record of records) {
    if (!byWord.has(record.wordId)) {
      byWord.set(record.wordId, []);
    }
    byWord.get(record.wordId)?.push(record);
  }

  const memoryMap = new Map<string, MemoryState>();
  for (const word of words) {
    const attempts = byWord.get(word.id) ?? [];
    attempts.sort((a, b) => parseRecordTime(a.date).getTime() - parseRecordTime(b.date).getTime());

    let state = buildInitialState(word.id);
    for (const attempt of attempts) {
      state = applyAttempt(state, attempt, modeSettings, now);
    }
    memoryMap.set(word.id, state);
  }

  return memoryMap;
}

function calcReviewPriority(memory: MemoryState, now: Date): number {
  const dueAt = memory.nextReviewAt;
  const overdueMinutes = dueAt ? Math.max(0, (now.getTime() - dueAt.getTime()) / (60 * 1000)) : 0;
  const wrongRate = memory.reviewCount > 0 ? memory.wrongCount / memory.reviewCount : 0;
  const speedPenalty = memory.avgTimeSpent > 0 ? Math.max(0, memory.avgTimeSpent - 8) * 0.5 : 0;
  return overdueMinutes + wrongRate * 100 + speedPenalty;
}

function calcNewWordPriority(wordId: string): number {
  const hash = Array.from(wordId).reduce((acc, char) => acc + char.charCodeAt(0), 0);
  return hash % 97;
}

export function generateDailyPlan(
  words: SchedulerWord[],
  records: StudyRecordLite[],
  config: SchedulerConfig
): DailyPlanResult {
  const now = config.now ?? new Date();
  const modeSettings = getModeSettings(config.mode);
  const goal = clampGoal(config.dailyGoal);

  const memoryMap = buildMemoryMap(words, records, config.mode, now);
  const reviewCandidates: PlanItem[] = [];
  const newCandidates: PlanItem[] = [];

  for (const word of words) {
    const memory = memoryMap.get(word.id) ?? buildInitialState(word.id);
    const hasHistory = memory.reviewCount > 0;

    if (!hasHistory) {
      const newItem = new PlanItemModel();
      newItem.wordId = word.id;
      newItem.type = 'new';
      newItem.priority = calcNewWordPriority(word.id);
      newItem.dueAt = null;
      newCandidates.push(newItem);
      continue;
    }

    if (memory.nextReviewAt && memory.nextReviewAt.getTime() <= now.getTime()) {
      const reviewItem = new PlanItemModel();
      reviewItem.wordId = word.id;
      reviewItem.type = 'review';
      reviewItem.priority = calcReviewPriority(memory, now);
      reviewItem.dueAt = memory.nextReviewAt;
      reviewCandidates.push(reviewItem);
    }
  }

  reviewCandidates.sort((a, b) => b.priority - a.priority);
  newCandidates.sort((a, b) => b.priority - a.priority);

  let targetReview = Math.round(goal * (1 - modeSettings.newWordRatio));
  let targetNew = goal - targetReview;

  targetReview = Math.min(targetReview, reviewCandidates.length);
  targetNew = Math.min(targetNew, newCandidates.length);

  const remaining = goal - (targetReview + targetNew);
  if (remaining > 0) {
    const extraReview = Math.min(remaining, reviewCandidates.length - targetReview);
    targetReview += extraReview;
  }

  const remainingAfterReview = goal - (targetReview + targetNew);
  if (remainingAfterReview > 0) {
    const extraNew = Math.min(remainingAfterReview, newCandidates.length - targetNew);
    targetNew += extraNew;
  }

  const selectedReviews = reviewCandidates.slice(0, targetReview);
  const selectedNew = newCandidates.slice(0, targetNew);

  const result = new DailyPlanResultModel();
  selectedReviews.forEach(item => result.items.push(item));
  selectedNew.forEach(item => result.items.push(item));
  result.reviewDueCount = reviewCandidates.length;
  result.selectedReviewCount = selectedReviews.length;
  result.selectedNewCount = selectedNew.length;
  return result;
}

export function resolveMode(input: string): ReviewMode {
  if (input === 'sprint' || input === 'light' || input === 'standard') {
    return input;
  }
  return 'standard';
}
