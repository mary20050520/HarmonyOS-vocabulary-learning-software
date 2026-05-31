import promptAction from '@ohos.promptAction';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { audio } from '@kit.AudioKit';
import { fileIo } from '@kit.CoreFileKit';
import { media } from '@kit.MediaKit';
import { http } from '@kit.NetworkKit';

const PRONUNCIATION_BASE_URLS: string[] = [
  'http://dict.youdao.com/dictvoice',
  'https://dict.youdao.com/dictvoice'
];

export class PronunciationPlayer {
  private static currentPlayer?: media.AVPlayer;
  private static currentFd: number = -1;

  private static buildAudioUrl(baseUrl: string, word: string): string {
    return `${baseUrl}?audio=${encodeURIComponent(word)}&type=2`;
  }

  private static async releaseCurrentPlayer(): Promise<void> {
    if (!PronunciationPlayer.currentPlayer) return;
    try {
      await PronunciationPlayer.currentPlayer.release();
    } catch (e) {
    }
    PronunciationPlayer.currentPlayer = undefined;
    if (PronunciationPlayer.currentFd >= 0) {
      try {
        fileIo.closeSync(PronunciationPlayer.currentFd);
      } catch (e) {
      }
      PronunciationPlayer.currentFd = -1;
    }
  }

  private static showFailure(message: string): void {
    try {
      promptAction.showToast({ message, duration: 1800 });
    } catch (e) {
    }
  }

  private static formatError(error: BusinessError): string {
    if (error && error.code) {
      return `${error.code}: ${error.message}`;
    }
    return '未知错误';
  }

  private static async downloadAudio(context: common.Context, url: string): Promise<string> {
    const httpRequest = http.createHttp();
    try {
      console.info(`PronunciationPlayer download: ${url}`);
      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 8000,
        readTimeout: 8000
      });

      console.info(`PronunciationPlayer response: ${response.responseCode}`);
      if (response.responseCode !== 200) {
        throw { code: response.responseCode, message: '发音接口返回异常' } as BusinessError;
      }

      const data = response.result as ArrayBuffer;
      if (!data || data.byteLength <= 0) {
        throw { code: 5400106, message: '发音接口返回空音频' } as BusinessError;
      }

      const filePath = `${context.cacheDir}/pronunciation_${Date.now()}.mp3`;
      const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, data);
      fileIo.closeSync(file.fd);
      console.info(`PronunciationPlayer saved: ${filePath}, ${data.byteLength} bytes`);
      return filePath;
    } finally {
      httpRequest.destroy();
    }
  }

  private static async playWithFile(filePath: string): Promise<void> {
    await PronunciationPlayer.releaseCurrentPlayer();
    const player = await media.createAVPlayer();
    PronunciationPlayer.currentPlayer = player;
    const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
    const stat = fileIo.statSync(filePath);
    PronunciationPlayer.currentFd = file.fd;

    return new Promise<void>((resolve, reject) => {
      let finished = false;

      const fail = (error: BusinessError) => {
        if (finished) return;
        finished = true;
        console.error(`PronunciationPlayer failed: ${PronunciationPlayer.formatError(error)}`);
        reject(error);
      };

      player.on('stateChange', (state) => {
        console.info(`PronunciationPlayer state: ${state}`);
        if (state === 'initialized') {
          player.audioRendererInfo = {
            usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
            rendererFlags: 0
          };
          player.prepare().catch((error: BusinessError) => fail(error));
        } else if (state === 'prepared') {
          player.play().catch((error: BusinessError) => fail(error));
        } else if (state === 'playing') {
          if (!finished) {
            finished = true;
            resolve();
          }
        } else if (state === 'error') {
          fail({ code: 5400102, message: '播放器进入 error 状态' } as BusinessError);
        }
      });

      player.on('error', (error: BusinessError) => fail(error));
      console.info(`PronunciationPlayer fdSrc: ${filePath}, ${stat.size} bytes`);
      player.fdSrc = {
        fd: file.fd,
        offset: 0,
        length: stat.size
      };
    });
  }

  static async play(word: string, context: common.Context): Promise<void> {
    const audioWord = word.trim();
    if (!audioWord) return;

    let lastError = '未知错误';
    for (let i = 0; i < PRONUNCIATION_BASE_URLS.length; i++) {
      try {
        const url = PronunciationPlayer.buildAudioUrl(PRONUNCIATION_BASE_URLS[i], audioWord);
        const filePath = await PronunciationPlayer.downloadAudio(context, url);
        await PronunciationPlayer.playWithFile(filePath);
        return;
      } catch (error) {
        lastError = PronunciationPlayer.formatError(error as BusinessError);
        console.error(`PronunciationPlayer source failed: ${lastError}`);
      }
    }

    PronunciationPlayer.showFailure(`发音播放失败：${lastError}`);
  }
}
