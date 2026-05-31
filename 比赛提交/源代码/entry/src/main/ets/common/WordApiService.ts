import { http } from '@kit.NetworkKit';

export interface WordLookupResult {
  word: string;
  phonetic: string;
  definitions: string[];
  examples: string[];
}

class YouDaoEntry {
  explain: string = '';
  entry: string = '';
}

class YouDaoEc {
  exam_type: string[] = [];
  word: YouDaoEntry[] = [];
}

class YouDaoResult {
  ec: YouDaoEc = new YouDaoEc();
}

class YouDaoResponse {
  result: YouDaoResult = new YouDaoResult();
}

export class WordApiService {
  static async lookupWord(word: string): Promise<WordLookupResult | null> {
    if (!word || word.trim().length === 0) {
      return null;
    }

    const cleanWord = word.trim().toLowerCase().replace(/[^a-z-]/g, '');
    if (cleanWord.length === 0) {
      return null;
    }

    const httpRequest = http.createHttp();

    try {
      const suggestUrl = `https://dict.youdao.com/suggest?num=1&ver=3.0&doctype=json&cache=false&le=en&q=${encodeURIComponent(cleanWord)}`;
      const response = await httpRequest.request(suggestUrl, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 4000,
        readTimeout: 4000
      });

      if (response.responseCode !== 200) {
        httpRequest.destroy();
        return null;
      }

      const raw = response.result as string;
      httpRequest.destroy();

      if (!raw || raw.trim().length === 0) {
        return null;
      }

      const data = JSON.parse(raw);
      const result: WordLookupResult = {
        word: cleanWord,
        phonetic: '',
        definitions: [],
        examples: []
      };

      if (data && data.result && data.result.ec && data.result.ec.word && data.result.ec.word.length > 0) {
        const wordEntries = data.result.ec.word as YouDaoEntry[];
        wordEntries.forEach((entry: YouDaoEntry) => {
          if (entry.explain && entry.explain.trim().length > 0) {
            result.definitions.push(entry.explain);
          }
        });

        if (data.result.ec.exam_type && data.result.ec.exam_type.length > 0) {
          const examTypes = data.result.ec.exam_type as string[];
          result.phonetic = examTypes.join(' ');
        }
      }

      if (result.definitions.length === 0) {
        return null;
      }

      return result;
    } catch (e) {
      try {
        httpRequest.destroy();
      } catch (e2) {
      }
      return null;
    }
  }
}
