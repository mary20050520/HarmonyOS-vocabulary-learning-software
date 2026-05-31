import { preferences } from '@kit.ArkData';
import { http } from '@kit.NetworkKit';
import { common } from '@kit.AbilityKit';
import { BUILTIN_WORDS_JSON } from './BuiltInWordPacks';

const BASE_URL = 'http://192.168.189.1:82';

export type WordPackType = 'cet4' | 'cet6' | 'ielts';

export interface WordPackOption {
  id: WordPackType;
  label: string;
}

export interface LocalWord {
  id: string;
  word: string;
  phonetic?: string;
  definition: string;
  example?: string;
  category: string;
  masteryLevel: number;
}

export interface LocalStudyRecord {
  userId: number;
  wordId: string;
  date: string;
  result: 'correct' | 'wrong';
  timeSpent: number;
}

export interface WordCacheMeta {
  count: number;
  lastSyncAt: string;
  source: string;
}

export interface ExampleTarget {
  word: string;
  example?: string;
}

interface BuiltInWordItem {
  id: string;
  word: string;
  phonetic?: string;
  definition: string;
  example?: string;
  category: string;
  masteryLevel: number;
}

class RecordsApiItem {
  wordId: string = '';
  date: string = '';
  result: 'correct' | 'wrong' = 'wrong';
  timeSpent: number = 0;
}

class RecordsApiResponse {
  statusCode: number = 0;
  message: string = '';
  data: RecordsApiItem[] = [];
}

class SubmitData {
  userId: number = 0;
  wordId: string = '';
  result: string = '';
  timeSpent: number = 0;
}

// AI辅助参考：DeepSeek API, 2026-04，参考 Preferences 基础读写流程；
// 四命名空间拆分（word_prefs / study_records / user_prefs / user_favorites）、
// 滚动淘汰（records>5000）和断点续学逻辑由人工设计。
const WORD_PREF_NAME = 'word_prefs';
const MASTERY_KEY = 'word_mastery';
const WORD_KEY = 'words';
const WORD_SYNC_AT_KEY = 'words_sync_at';
const WORD_SOURCE_KEY = 'words_source';
const WORD_BUILTIN_VERSION_KEY = 'words_builtin_version';
const WORD_BUILTIN_VERSION = '3packs_v1';

let _inMemoryWords: LocalWord[] | null = null;

const EXAMPLE_CACHE_KEY = 'word_examples';
const DICT_API = 'https://api.dictionaryapi.dev/api/v2/entries/en/';

// AI辅助参考：DeepSeek-V4 API, 2026-03，下列词性特征字分类曾参考 AI 建议；
// 模板抽样、降级链与沙箱读写由项目组实现。
function generateExample(word: string, definition: string): string {
  const nounTemplates: string[] = [
    `The ${word} is essential for success.`,
    `We discussed the ${word} in class today.`,
    `${word.charAt(0).toUpperCase() + word.slice(1)} plays a key role in this field.`,
    `I learned about ${word} from my teacher.`
  ];
  const verbTemplates: string[] = [
    `They ${word} every day without fail.`,
    `You should ${word} before making a decision.`,
    `She ${word}s with great care.`,
    `We need to ${word} this matter urgently.`
  ];
  const adjTemplates: string[] = [
    `This is a very ${word} outcome.`,
    `The result proved to be ${word}.`,
    `It is ${word} to keep practicing.`,
    `A ${word} approach makes all the difference.`
  ];
  const advTemplates: string[] = [
    `He completed the task ${word}.`,
    `She spoke ${word} at the meeting.`,
    `Things improved ${word} over time.`,
    `They acted ${word} in that situation.`
  ];
  const genericTemplates: string[] = [
    `"${word}" is a useful word to know.`,
    `Can you use "${word}" in a sentence?`,
    `Learning "${word}" helps expand vocabulary.`
  ];

  const defLower = definition.toLowerCase();
  if (defLower.startsWith('n.') || defLower.includes(' n.') || defLower.startsWith('n ')) {
    return nounTemplates[Math.floor(Math.random() * nounTemplates.length)];
  }
  if (defLower.startsWith('v.') || defLower.includes(' v.') || defLower.startsWith('vt.') || defLower.startsWith('vi.')) {
    return verbTemplates[Math.floor(Math.random() * verbTemplates.length)];
  }
  if (defLower.startsWith('adj.') || defLower.includes(' adj.') || defLower.startsWith('a.') || defLower.includes(' a.')) {
    return adjTemplates[Math.floor(Math.random() * adjTemplates.length)];
  }
  if (defLower.startsWith('adv.') || defLower.includes(' adv.')) {
    return advTemplates[Math.floor(Math.random() * advTemplates.length)];
  }

  const defParts = definition.split(/[,;，；]/);
  const firstMeaning = defParts[0].trim();
  if (firstMeaning.includes('的') || firstMeaning.includes('地') || firstMeaning.startsWith('adj') || firstMeaning.startsWith('a.')) {
    return adjTemplates[Math.floor(Math.random() * adjTemplates.length)];
  }
  if (firstMeaning.startsWith('v') || firstMeaning.includes('使')) {
    return verbTemplates[Math.floor(Math.random() * verbTemplates.length)];
  }

  return genericTemplates[Math.floor(Math.random() * genericTemplates.length)];
}

const RECORD_PREF_NAME = 'study_records';
const RECORD_KEY = 'records';

const SOURCE_API = 'api';
const SOURCE_CACHE = 'cache';
const SOURCE_SEED = 'seed';

const CET4_URL = 'https://raw.githubusercontent.com/KyleBing/english-vocabulary/master/3%20%E5%9B%9B%E7%BA%A7-%E4%B9%B1%E5%BA%8F.txt';
const CET6_URL = 'https://raw.githubusercontent.com/KyleBing/english-vocabulary/master/4%20%E5%85%AD%E7%BA%A7-%E4%B9%B1%E5%BA%8F.txt';
const IELTS_URL = 'https://raw.githubusercontent.com/fanhongtao/IELTS/master/IELTS%20Word%20List.txt';

// AI辅助参考：Kimi, 2026-03-18，辅助生成少量离线调试种子词；
// 释义、例句和字段格式已人工核验。
const SEED_WORDS: LocalWord[] = [
  { id: 'w001', word: 'serendipity', phonetic: '/ˌserənˈdɪpəti/', definition: 'n. 意外发现美好事物的能力；机缘巧合', example: 'Meeting her was pure serendipity.', category: '高频', masteryLevel: 0 },
  { id: 'w002', word: 'resilient', phonetic: '/rɪˈzɪliənt/', definition: 'adj. 有韧性的；能迅速恢复的', example: 'Children are often more resilient than adults.', category: '高频', masteryLevel: 0 },
  { id: 'w003', word: 'meticulous', phonetic: '/məˈtɪkjələs/', definition: 'adj. 一丝不苟的；严谨细致的', example: 'She keeps meticulous notes in class.', category: '学习', masteryLevel: 0 },
  { id: 'w004', word: 'coherent', phonetic: '/kəʊˈhɪərənt/', definition: 'adj. 连贯的；条理清晰的', example: 'Your argument is clear and coherent.', category: '学习', masteryLevel: 0 },
  { id: 'w005', word: 'allocate', phonetic: '/ˈæləkeɪt/', definition: 'v. 分配；拨给', example: 'We need to allocate more time to revision.', category: '工作', masteryLevel: 0 },
  { id: 'w006', word: 'feasible', phonetic: '/ˈfiːzəbl/', definition: 'adj. 可行的', example: 'The plan is feasible within two weeks.', category: '工作', masteryLevel: 0 },
  { id: 'w007', word: 'enhance', phonetic: '/ɪnˈhɑːns/', definition: 'v. 提升；增强', example: 'Practice can enhance your listening skills.', category: '学习', masteryLevel: 0 },
  { id: 'w008', word: 'retain', phonetic: '/rɪˈteɪn/', definition: 'v. 保留；记住', example: 'Images help retain new vocabulary.', category: '高频', masteryLevel: 0 },
  { id: 'w009', word: 'trigger', phonetic: '/ˈtrɪɡə(r)/', definition: 'v./n. 触发；诱因', example: 'A reminder can trigger memory recall.', category: '高频', masteryLevel: 0 },
  { id: 'w010', word: 'insight', phonetic: '/ˈɪnsaɪt/', definition: 'n. 洞察；深刻见解', example: 'The data gives us useful insights.', category: '工作', masteryLevel: 0 },
  { id: 'w011', word: 'adapt', phonetic: '/əˈdæpt/', definition: 'v. 适应；调整', example: 'Students adapt quickly to new tools.', category: '高频', masteryLevel: 0 },
  { id: 'w012', word: 'precise', phonetic: '/prɪˈsaɪs/', definition: 'adj. 精确的；准确的', example: 'Use precise words in your report.', category: '学习', masteryLevel: 0 },
  { id: 'w013', word: 'accelerate', phonetic: '/əkˈseləreɪt/', definition: 'v. 加速；促进', example: 'Spaced review can accelerate learning.', category: '高频', masteryLevel: 0 },
  { id: 'w014', word: 'assess', phonetic: '/əˈses/', definition: 'v. 评估；评价', example: 'Teachers assess progress every week.', category: '学习', masteryLevel: 0 },
  { id: 'w015', word: 'consistent', phonetic: '/kənˈsɪstənt/', definition: 'adj. 持续一致的', example: 'Be consistent with daily practice.', category: '高频', masteryLevel: 0 },
  { id: 'w016', word: 'recall', phonetic: '/rɪˈkɔːl/', definition: 'v./n. 回忆；回想', example: 'Try to recall the meaning first.', category: '学习', masteryLevel: 0 },
  { id: 'w017', word: 'immerse', phonetic: '/ɪˈmɜːs/', definition: 'v. 使沉浸；专注投入', example: 'Immerse yourself in English podcasts.', category: '日常', masteryLevel: 0 },
  { id: 'w018', word: 'compelling', phonetic: '/kəmˈpelɪŋ/', definition: 'adj. 引人入胜的；令人信服的', example: 'She gave a compelling speech.', category: '工作', masteryLevel: 0 },
  { id: 'w019', word: 'context', phonetic: '/ˈkɒntekst/', definition: 'n. 语境；上下文', example: 'Learn words in context, not alone.', category: '学习', masteryLevel: 0 },
  { id: 'w020', word: 'retainable', phonetic: '/rɪˈteɪnəbəl/', definition: 'adj. 易于记住的', example: 'Short stories make words retainable.', category: '学习', masteryLevel: 0 },
  { id: 'w021', word: 'ambitious', phonetic: '/æmˈbɪʃəs/', definition: 'adj. 有抱负的；雄心勃勃的', example: 'Set an ambitious but realistic goal.', category: '高频', masteryLevel: 0 },
  { id: 'w022', word: 'collaborate', phonetic: '/kəˈlæbəreɪt/', definition: 'v. 协作；合作', example: 'Teams collaborate across devices.', category: '工作', masteryLevel: 0 },
  { id: 'w023', word: 'portable', phonetic: '/ˈpɔːtəbl/', definition: 'adj. 便携的；可移植的', example: 'A tablet is portable and convenient.', category: '日常', masteryLevel: 0 },
  { id: 'w024', word: 'fragment', phonetic: '/ˈfræɡmənt/', definition: 'n. 碎片；片段', example: 'Use fragments of time to learn words.', category: '高频', masteryLevel: 0 },
  { id: 'w025', word: 'optimize', phonetic: '/ˈɒptɪmaɪz/', definition: 'v. 优化；使最优', example: 'Algorithms optimize the review order.', category: '工作', masteryLevel: 0 },
  { id: 'w026', word: 'prioritize', phonetic: '/praɪˈɒrətaɪz/', definition: 'v. 确定优先级', example: 'Prioritize hard words first.', category: '学习', masteryLevel: 0 },
  { id: 'w027', word: 'revision', phonetic: '/rɪˈvɪʒn/', definition: 'n. 复习；修订', example: 'Daily revision prevents forgetting.', category: '学习', masteryLevel: 0 },
  { id: 'w028', word: 'fluency', phonetic: '/ˈfluːənsi/', definition: 'n. 流利；流畅', example: 'Fluency comes from active usage.', category: '高频', masteryLevel: 0 },
  { id: 'w029', word: 'motivate', phonetic: '/ˈməʊtɪveɪt/', definition: 'v. 激励；激发', example: 'Visible progress can motivate learners.', category: '日常', masteryLevel: 0 },
  { id: 'w030', word: 'sustain', phonetic: '/səˈsteɪn/', definition: 'v. 维持；持续', example: 'Sustain your pace for better results.', category: '高频', masteryLevel: 0 },
  { id: 'w031', word: 'abandon', phonetic: '/əˈbændən/', definition: 'v. 放弃；抛弃', example: 'Never abandon your goals.', category: '高频', masteryLevel: 0 },
  { id: 'w032', word: 'barrier', phonetic: '/ˈbæriə(r)/', definition: 'n. 障碍；屏障', example: 'Language is not a barrier.', category: '高频', masteryLevel: 0 },
  { id: 'w033', word: 'capture', phonetic: '/ˈkæptʃə(r)/', definition: 'v. 捕获；吸引', example: 'The photo captures the moment.', category: '高频', masteryLevel: 0 },
  { id: 'w034', word: 'demonstrate', phonetic: '/ˈdemənstreɪt/', definition: 'v. 展示；演示', example: 'Can you demonstrate the feature?', category: '工作', masteryLevel: 0 },
  { id: 'w035', word: 'elaborate', phonetic: '/ɪˈlæbərət/', definition: 'adj./v. 详尽的；详细说明', example: 'Please elaborate on your idea.', category: '学习', masteryLevel: 0 },
  { id: 'w036', word: 'flourish', phonetic: '/ˈflʌrɪʃ/', definition: 'v. 繁荣；茁壮成长', example: 'Businesses flourish here.', category: '高频', masteryLevel: 0 },
  { id: 'w037', word: 'genuine', phonetic: '/ˈdʒenjuɪn/', definition: 'adj. 真正的；真诚的', example: 'She showed genuine interest.', category: '日常', masteryLevel: 0 },
  { id: 'w038', word: 'highlight', phonetic: '/ˈhaɪlaɪt/', definition: 'v./n. 强调；亮点', example: 'Let me highlight the key points.', category: '工作', masteryLevel: 0 },
  { id: 'w039', word: 'implement', phonetic: '/ˈɪmplɪment/', definition: 'v. 实施；执行', example: 'We need to implement the plan.', category: '工作', masteryLevel: 0 },
  { id: 'w040', word: 'justify', phonetic: '/ˈdʒʌstɪfaɪ/', definition: 'v. 证明...正当', example: 'How do you justify this decision?', category: '学习', masteryLevel: 0 },
  { id: 'w041', word: 'keen', phonetic: '/kiːn/', definition: 'adj. 热切的；敏锐的', example: 'She is keen on learning.', category: '学习', masteryLevel: 0 },
  { id: 'w042', word: 'leverage', phonetic: '/ˈliːvərɪdʒ/', definition: 'v./n. 利用；杠杆', example: 'Leverage technology wisely.', category: '工作', masteryLevel: 0 },
  { id: 'w043', word: 'momentum', phonetic: '/məˈmentəm/', definition: 'n. 动力；势头', example: 'Keep the momentum going.', category: '高频', masteryLevel: 0 },
  { id: 'w044', word: 'negotiate', phonetic: '/nɪˈɡəʊʃieɪt/', definition: 'v. 谈判；协商', example: 'Learn to negotiate effectively.', category: '工作', masteryLevel: 0 },
  { id: 'w045', word: 'outcome', phonetic: '/ˈaʊtkʌm/', definition: 'n. 结果；成果', example: 'The outcome was positive.', category: '高频', masteryLevel: 0 },
  { id: 'w046', word: 'perspective', phonetic: '/pəˈspektɪv/', definition: 'n. 观点；视角', example: 'Try a different perspective.', category: '学习', masteryLevel: 0 },
  { id: 'w047', word: 'quote', phonetic: '/kwəʊt/', definition: 'v./n. 引用；报价', example: 'Can I quote you on that?', category: '日常', masteryLevel: 0 },
  { id: 'w048', word: 'rational', phonetic: '/ˈræʃnəl/', definition: 'adj. 理性的；合理的', example: 'Make a rational choice.', category: '学习', masteryLevel: 0 },
  { id: 'w049', word: 'scheme', phonetic: '/skiːm/', definition: 'n./v. 计划；方案', example: 'The scheme is well designed.', category: '工作', masteryLevel: 0 },
  { id: 'w050', word: 'transform', phonetic: '/trænsˈfɔːm/', definition: 'v. 改变；转换', example: 'Technology can transform education.', category: '高频', masteryLevel: 0 },
  { id: 'w051', word: 'undergo', phonetic: '/ˌʌndəˈɡəʊ/', definition: 'v. 经历；经受', example: 'The system will undergo updates.', category: '高频', masteryLevel: 0 },
  { id: 'w052', word: 'verify', phonetic: '/ˈverɪfaɪ/', definition: 'v. 核实；验证', example: 'Please verify your email.', category: '日常', masteryLevel: 0 },
  { id: 'w053', word: 'welfare', phonetic: '/ˈwelfeə(r)/', definition: 'n. 福利；幸福', example: 'Social welfare is important.', category: '日常', masteryLevel: 0 },
  { id: 'w054', word: 'yield', phonetic: '/jiːld/', definition: 'v./n. 产出；屈服', example: 'The investment yields returns.', category: '工作', masteryLevel: 0 },
  { id: 'w055', word: 'crucial', phonetic: '/ˈkruːʃl/', definition: 'adj. 至关重要的', example: 'This step is crucial.', category: '高频', masteryLevel: 0 },
  { id: 'w056', word: 'dilemma', phonetic: '/dɪˈlemə/', definition: 'n. 困境；进退两难', example: 'Face a moral dilemma.', category: '学习', masteryLevel: 0 },
  { id: 'w057', word: 'embrace', phonetic: '/ɪmˈbreɪs/', definition: 'v. 拥抱；欣然接受', example: 'Embrace new challenges.', category: '日常', masteryLevel: 0 },
  { id: 'w058', word: 'feedback', phonetic: '/ˈfiːdbæk/', definition: 'n. 反馈；意见', example: 'Feedback helps us improve.', category: '工作', masteryLevel: 0 },
  { id: 'w059', word: 'gradual', phonetic: '/ˈɡrædʒuəl/', definition: 'adj. 逐渐的', example: 'Progress is gradual but steady.', category: '学习', masteryLevel: 0 },
  { id: 'w060', word: 'hypothesis', phonetic: '/haɪˈpɒθəsɪs/', definition: 'n. 假设；假说', example: 'Test your hypothesis.', category: '学习', masteryLevel: 0 }
];

function getDateTimeString(): string {
  const now = new Date();
  const year = now.getFullYear();
  const month = String(now.getMonth() + 1).padStart(2, '0');
  const day = String(now.getDate()).padStart(2, '0');
  const hour = String(now.getHours()).padStart(2, '0');
  const minute = String(now.getMinutes()).padStart(2, '0');
  const second = String(now.getSeconds()).padStart(2, '0');
  return `${year}-${month}-${day} ${hour}:${minute}:${second}`;
}

export class LocalDataService {
  static getDownloadablePacks(): WordPackOption[] {
    return [
      { id: 'cet4', label: '四级词库' },
      { id: 'cet6', label: '六级词库' },
      { id: 'ielts', label: '雅思词库' }
    ];
  }

  private static getPackLabel(pack: WordPackType): string {
    if (pack === 'cet4') {
      return '四级';
    }
    if (pack === 'cet6') {
      return '六级';
    }
    return '雅思';
  }

  private static getPackUrl(pack: WordPackType): string {
    if (pack === 'cet4') {
      return CET4_URL;
    }
    if (pack === 'cet6') {
      return CET6_URL;
    }
    return IELTS_URL;
  }

  private static sanitizeWord(input: string): string {
    return input
      .replace(/\*+/g, '')
      .replace(/\s+/g, ' ')
      .trim();
  }

  private static normalizeDefinition(input: string): string {
    return input
      .replace(/\s+/g, ' ')
      .trim();
  }

  private static buildWordId(pack: WordPackType, word: string, index: number): string {
    const safeWord = word.toLowerCase().replace(/[^a-z0-9]+/g, '_');
    return `${pack}_${safeWord}_${index}`;
  }

  // AI辅助参考：DeepSeek-V4, 2026-03-12，曾参考其正则捕获组思路；
  // 最终解析、清洗、异常行过滤和持久化逻辑由项目组人工改写。
  private static parseCetWords(rawText: string, pack: WordPackType): LocalWord[] {
    const lines = rawText.split(/\r?\n/);
    const words: LocalWord[] = [];
    const category = LocalDataService.getPackLabel(pack);

    lines.forEach((line, index) => {
      const trimmed = line.trim();
      if (trimmed.length === 0) {
        return;
      }
      if (!trimmed.includes('\t')) {
        return;
      }

      const parts = trimmed.split('\t').map(item => item.trim()).filter(item => item.length > 0);
      if (parts.length < 2) {
        return;
      }

      const wordText = LocalDataService.sanitizeWord(parts[0]);
      const definitionText = LocalDataService.normalizeDefinition(parts.slice(1).join(' '));
      if (wordText.length === 0 || definitionText.length === 0) {
        return;
      }

      const word: LocalWord = {
        id: LocalDataService.buildWordId(pack, wordText, index),
        word: wordText,
        phonetic: '',
        definition: definitionText,
        example: '',
        category,
        masteryLevel: 0
      };
      words.push(word);
    });

    return words;
  }

  private static parseIeltsWords(rawText: string): LocalWord[] {
    const lines = rawText.split(/\r?\n/);
    const words: LocalWord[] = [];

    lines.forEach((line, index) => {
      const trimmed = line.trim();
      if (trimmed.length === 0) {
        return;
      }

      if (trimmed.startsWith('Word List') ||
        trimmed.startsWith('README') ||
        trimmed.includes('雅思词汇词根+联想记忆法') ||
        trimmed.startsWith('范洪滔') ||
        trimmed.startsWith('2015-') ||
        trimmed.startsWith('...')) {
        return;
      }

      const splitMatched = trimmed.match(/^(.+?)(?:\t+|\s{2,})(.+)$/);
      if (!splitMatched) {
        return;
      }

      const wordPart = splitMatched[1].trim();
      const detailPart = splitMatched[2].trim();
      if (!/^[A-Za-z][A-Za-z\-*'. ]*$/.test(wordPart)) {
        return;
      }

      const wordText = LocalDataService.sanitizeWord(wordPart);
      let phoneticText = '';
      let definitionText = detailPart;

      const detailMatched = detailPart.match(/^(\[[^\]]+\]|\{[^}]+\}|\/[^/]+\/)\s+(.+)$/);
      if (detailMatched) {
        phoneticText = detailMatched[1].trim();
        definitionText = detailMatched[2];
      }

      definitionText = LocalDataService.normalizeDefinition(definitionText);

      if (wordText.length === 0 || definitionText.length === 0) {
        return;
      }

      const word: LocalWord = {
        id: LocalDataService.buildWordId('ielts', wordText, index),
        word: wordText,
        phonetic: phoneticText,
        definition: definitionText,
        example: '',
        category: '雅思',
        masteryLevel: 0
      };
      words.push(word);
    });

    return words;
  }

  private static mergeWords(existing: LocalWord[], incoming: LocalWord[]): LocalWord[] {
    const merged: LocalWord[] = [];
    const seen = new Set<string>();

    existing.forEach(item => {
      const key = `${item.category}|${item.word.toLowerCase()}`;
      if (!seen.has(key)) {
        merged.push(item);
        seen.add(key);
      }
    });

    incoming.forEach(item => {
      const key = `${item.category}|${item.word.toLowerCase()}`;
      if (!seen.has(key)) {
        merged.push(item);
        seen.add(key);
      }
    });

    return merged;
  }

  private static async fetchWordPack(pack: WordPackType): Promise<LocalWord[] | null> {
    const httpRequest = http.createHttp();
    try {
      const response = await httpRequest.request(LocalDataService.getPackUrl(pack), {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 20000,
        readTimeout: 30000
      });
      if (response.responseCode !== 200) {
        return null;
      }

      const text = response.result as string;
      if (!text || text.trim().length === 0) {
        return null;
      }

      if (pack === 'ielts') {
        const parsedIelts = LocalDataService.parseIeltsWords(text);
        return parsedIelts.length > 0 ? parsedIelts : null;
      }

      const parsedCet = LocalDataService.parseCetWords(text, pack);
      return parsedCet.length > 0 ? parsedCet : null;
    } catch (e) {
      return null;
    } finally {
      httpRequest.destroy();
    }
  }

  static async downloadWordsByPack(context: common.Context, pack: WordPackType): Promise<number> {
    const packWords = await LocalDataService.fetchWordPack(pack);
    if (!packWords || packWords.length === 0) {
      throw new Error('词库下载失败');
    }

    const cached = await LocalDataService.readWordCache(context);
    const baseWords = cached.length > 0 ? cached : LocalDataService.cloneSeedWords();
    const beforeCount = baseWords.length;
    const merged = LocalDataService.mergeWords(baseWords, packWords);
    await LocalDataService.saveWordCache(context, merged, SOURCE_API);
    return merged.length - beforeCount;
  }

  static async clearPackWords(context: common.Context, pack: WordPackType): Promise<number> {
    const cached = await LocalDataService.readWordCache(context);
    if (cached.length === 0) {
      return 0;
    }

    const category = LocalDataService.getPackLabel(pack);
    const before = cached.length;
    const kept = cached.filter(item => item.category !== category);
    await LocalDataService.saveWordCache(context, kept, SOURCE_CACHE);
    return before - kept.length;
  }

  private static cloneSeedWords(): LocalWord[] {
    const words: LocalWord[] = [];
    let presetWords: BuiltInWordItem[] = [];
    try {
      presetWords = JSON.parse(BUILTIN_WORDS_JSON) as BuiltInWordItem[];
    } catch (e) {
      presetWords = [];
    }
    const sourceWords = presetWords.length > 0 ? presetWords : SEED_WORDS;
    sourceWords.forEach(item => {
      const word: LocalWord = {
        id: item.id,
        word: item.word,
        phonetic: item.phonetic,
        definition: item.definition,
        example: item.example,
        category: item.category,
        masteryLevel: item.masteryLevel
      };
      words.push(word);
    });
    return words;
  }

  private static async readWordCache(context: common.Context): Promise<LocalWord[]> {
    const prefs = await preferences.getPreferences(context, WORD_PREF_NAME);
    const raw = await prefs.get(WORD_KEY, '[]');
    try {
      const parsed = JSON.parse(raw as string) as LocalWord[];
      if (parsed && parsed.length > 0) {
        return parsed;
      }
    } catch (e) {
    }
    return [];
  }

  private static async saveWordCache(context: common.Context, words: LocalWord[], source: string): Promise<void> {
    const prefs = await preferences.getPreferences(context, WORD_PREF_NAME);
    await prefs.put(WORD_KEY, JSON.stringify(words));
    await prefs.put(WORD_SYNC_AT_KEY, getDateTimeString());
    await prefs.put(WORD_SOURCE_KEY, source);
    await prefs.flush();
  }

  static async getWords(context: common.Context): Promise<LocalWord[]> {
    if (_inMemoryWords === null) {
      _inMemoryWords = LocalDataService.cloneSeedWords();
    }

    const prefs = await preferences.getPreferences(context, WORD_PREF_NAME);
    const masteryRaw = await prefs.get(MASTERY_KEY, '{}') as string;
    let masteryMap: Record<string, number> = {};
    try {
      masteryMap = JSON.parse(masteryRaw) as Record<string, number>;
    } catch (e) {
      masteryMap = {};
    }

    const exampleRaw = await prefs.get(EXAMPLE_CACHE_KEY, '{}') as string;
    let exampleCache: Record<string, string> = {};
    try {
      exampleCache = JSON.parse(exampleRaw) as Record<string, string>;
    } catch (e) {
      exampleCache = {};
    }

    const result: LocalWord[] = [];
    _inMemoryWords.forEach(source => {
      const savedMastery = masteryMap[source.id];
      let wordExample = '';
      if (source.example && source.example.length > 0) {
        wordExample = source.example;
      } else if (exampleCache[source.word]) {
        wordExample = exampleCache[source.word];
      } else {
        wordExample = generateExample(source.word, source.definition);
      }
      const word: LocalWord = {
        id: source.id,
        word: source.word,
        phonetic: source.phonetic,
        definition: source.definition,
        example: wordExample,
        category: source.category,
        masteryLevel: savedMastery !== undefined ? savedMastery : source.masteryLevel
      };
      result.push(word);
    });

    return result;
  }

  static async fetchRealExamples(context: common.Context, wordList: string[]): Promise<Record<string, string>> {
    const prefs = await preferences.getPreferences(context, WORD_PREF_NAME);
    const exampleRaw = await prefs.get(EXAMPLE_CACHE_KEY, '{}') as string;
    let exampleCache: Record<string, string> = {};
    try {
      exampleCache = JSON.parse(exampleRaw) as Record<string, string>;
    } catch (e) {
      exampleCache = {};
    }

    const missing = wordList.filter(w => !exampleCache[w]);
    if (missing.length === 0) {
      return exampleCache;
    }

    const batch = missing.slice(0, 10);

    for (let i = 0; i < batch.length; i++) {
      const word = batch[i];
      try {
        const httpRequest = http.createHttp();
        const response = await httpRequest.request(`${DICT_API}${encodeURIComponent(word)}`, {
          method: http.RequestMethod.GET,
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: 5000,
          readTimeout: 5000
        });
        httpRequest.destroy();

        if (response.responseCode === 200) {
          const data = JSON.parse(response.result as string) as Array<Record<string, Object>>;
          if (data && data.length > 0 && data[0]) {
            const meanings = data[0]['meanings'] as Array<Record<string, Object>>;
            if (meanings && meanings.length > 0) {
              for (let j = 0; j < meanings.length; j++) {
                const definitions = meanings[j]['definitions'] as Array<Record<string, Object>>;
                if (definitions && definitions.length > 0) {
                  for (let k = 0; k < definitions.length; k++) {
                    const ex = definitions[k]['example'] as string;
                    if (ex && ex.length > 0 && ex.length < 200) {
                      exampleCache[word] = ex;
                      break;
                    }
                  }
                }
                if (exampleCache[word]) {
                  break;
                }
              }
            }
          }
        }
      } catch (e) {
        // skip this word
      }
    }

    if (missing.length > batch.length) {
      for (let i = batch.length; i < missing.length; i++) {
        // mark as tried (won't retry until cache cleared)
        if (!exampleCache[missing[i]]) {
          exampleCache[missing[i]] = '';
        }
      }
    }

    await prefs.put(EXAMPLE_CACHE_KEY, JSON.stringify(exampleCache));
    await prefs.flush();
    return exampleCache;
  }

  static async applyExamplesToWords(context: common.Context, words: ExampleTarget[]): Promise<void> {
    const wordNames: string[] = [];
    words.forEach(w => {
      wordNames.push(w.word);
    });

    if (wordNames.length === 0) {
      return;
    }

    const cache = await LocalDataService.fetchRealExamples(context, wordNames);
    words.forEach(w => {
      const realExample = cache[w.word];
      if (realExample && realExample.length > 0) {
        w.example = realExample;
      }
    });
  }

  static async downloadWordsFromApi(context: common.Context): Promise<number> {
    try {
      return await LocalDataService.downloadWordsByPack(context, 'cet4');
    } catch (e) {
      const cached = await LocalDataService.readWordCache(context);
      if (cached.length > 0) {
        return cached.length;
      }
      const seeded = LocalDataService.cloneSeedWords();
      await LocalDataService.saveWordCache(context, seeded, SOURCE_SEED);
      return seeded.length;
    }
  }

  static async clearWordCache(context: common.Context): Promise<void> {
    const prefs = await preferences.getPreferences(context, WORD_PREF_NAME);
    await prefs.put(MASTERY_KEY, '{}');
    _inMemoryWords = LocalDataService.cloneSeedWords();
    await prefs.flush();
  }

  static async getWordCacheMeta(context: common.Context): Promise<WordCacheMeta> {
    if (_inMemoryWords === null) {
      _inMemoryWords = LocalDataService.cloneSeedWords();
    }
    const meta: WordCacheMeta = {
      count: _inMemoryWords.length,
      lastSyncAt: '',
      source: SOURCE_SEED
    };
    return meta;
  }

  static async saveWords(context: common.Context, words: LocalWord[]): Promise<void> {
    const prefs = await preferences.getPreferences(context, WORD_PREF_NAME);
    const masteryMap: Record<string, number> = {};
    words.forEach(item => {
      masteryMap[item.id] = item.masteryLevel;
    });
    await prefs.put(MASTERY_KEY, JSON.stringify(masteryMap));
    await prefs.flush();
  }

  static async loadAllRecords(context: common.Context): Promise<LocalStudyRecord[]> {
    const prefs = await preferences.getPreferences(context, RECORD_PREF_NAME);
    const raw = await prefs.get(RECORD_KEY, '[]');
    try {
      const parsed = JSON.parse(raw as string) as LocalStudyRecord[];
      return parsed || [];
    } catch (e) {
      return [];
    }
  }

  private static async writeAllRecords(context: common.Context, records: LocalStudyRecord[]): Promise<void> {
    const prefs = await preferences.getPreferences(context, RECORD_PREF_NAME);
    const kept = records.length > 5000 ? records.slice(records.length - 5000) : records;
    await prefs.put(RECORD_KEY, JSON.stringify(kept));
    await prefs.flush();
  }

  // AI辅助参考：DeepSeek API, 2026-04，曾参考字段校验建议；
  // 离线 study_records 队列和同步策略由项目组完成。
  private static async fetchRecordsFromApi(userId: number): Promise<LocalStudyRecord[] | null> {
    if (userId <= 0) {
      return null;
    }

    const httpRequest = http.createHttp();
    try {
      const url = `${BASE_URL}/Records/List?userId=${userId}&t=${Date.now()}`;
      const response = await httpRequest.request(url, { method: http.RequestMethod.GET });
      if (response.responseCode !== 200) {
        return null;
      }
      const parsed = JSON.parse(response.result as string) as RecordsApiResponse;
      if (parsed.statusCode !== 200 || !parsed.data) {
        return null;
      }

      const list: LocalStudyRecord[] = [];
      parsed.data.forEach(item => {
        const record: LocalStudyRecord = {
          userId,
          wordId: item.wordId,
          date: item.date,
          result: item.result,
          timeSpent: item.timeSpent
        };
        list.push(record);
      });
      return list;
    } catch (e) {
      return null;
    } finally {
      httpRequest.destroy();
    }
  }

  static async listRecords(context: common.Context, userId: number): Promise<LocalStudyRecord[]> {
    const local = await LocalDataService.loadAllRecords(context);
    return local.filter(item => item.userId === userId || item.userId === 0 || !item.userId);
  }

  static async submitRecord(
    context: common.Context,
    userId: number,
    wordId: string,
    result: 'correct' | 'wrong',
    timeSpent: number
  ): Promise<void> {
    const local = await LocalDataService.loadAllRecords(context);
    const record: LocalStudyRecord = {
      userId,
      wordId,
      result,
      timeSpent,
      date: getDateTimeString()
    };
    local.push(record);
    await LocalDataService.writeAllRecords(context, local);
  }

  static async updateWordMastery(
    context: common.Context,
    wordId: string,
    result: 'correct' | 'wrong'
  ): Promise<void> {
    if (_inMemoryWords === null) {
      _inMemoryWords = LocalDataService.cloneSeedWords();
    }

    const prefs = await preferences.getPreferences(context, WORD_PREF_NAME);
    const masteryRaw = await prefs.get(MASTERY_KEY, '{}') as string;
    let masteryMap: Record<string, number> = {};
    try {
      masteryMap = JSON.parse(masteryRaw) as Record<string, number>;
    } catch (e) {
      masteryMap = {};
    }

    const currentMastery = masteryMap[wordId] ?? 0;
    const delta = result === 'correct' ? 5 : -8;
    const next = Math.max(0, Math.min(100, currentMastery + delta));
    masteryMap[wordId] = next;

    const index = _inMemoryWords.findIndex(item => item.id === wordId);
    if (index >= 0) {
      _inMemoryWords[index].masteryLevel = next;
    }

    await prefs.put(MASTERY_KEY, JSON.stringify(masteryMap));
    await prefs.flush();
  }
}
