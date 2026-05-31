import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export class FavoriteManager {
  private static readonly PREF_NAME = 'user_favorites';
  private static readonly KEY_FAVORITES = 'favorite_ids';

  // 获取所有收藏的单词ID
  static async getFavorites(context: common.Context): Promise<string[]> {
    try {
      const prefs = await preferences.getPreferences(context, FavoriteManager.PREF_NAME);
      const val = await prefs.get(FavoriteManager.KEY_FAVORITES, '[]');
      return JSON.parse(val as string);
    } catch (e) {
      return [];
    }
  }

  // 检查是否收藏
  static async isFavorite(context: common.Context, wordId: string): Promise<boolean> {
    const list = await FavoriteManager.getFavorites(context);
    return list.includes(wordId);
  }

  // 切换收藏状态 (收藏 <-> 取消)
  static async toggleFavorite(context: common.Context, wordId: string): Promise<boolean> {
    try {
      const prefs = await preferences.getPreferences(context, FavoriteManager.PREF_NAME);
      const list = await FavoriteManager.getFavorites(context);

      let isFav = false;
      if (list.includes(wordId)) {
        // 取消收藏
        const index = list.indexOf(wordId);
        list.splice(index, 1);
        isFav = false;
      } else {
        // 添加收藏
        list.push(wordId);
        isFav = true;
      }

      await prefs.put(FavoriteManager.KEY_FAVORITES, JSON.stringify(list));
      await prefs.flush();
      return isFav;
    } catch (e) {
      return false;
    }
  }
}
