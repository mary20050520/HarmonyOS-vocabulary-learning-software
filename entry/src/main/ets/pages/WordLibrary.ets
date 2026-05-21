import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';
import { http } from '@kit.NetworkKit';
// 务必确保 AppConfig 路径正确
import { AppConfig } from '../common/AppConfig';

interface Word {
  id: string;
  word: string;
  phonetic?: string;
  definition: string;
  example?: string;
  category: string;
  masteryLevel: number;
}

// 定义后端返回的数据结构
class WordsResponse {
  statusCode: number = 0;
  message: string = '';
  data: Word[] = [];
}

@Entry
@Component
struct WordLibrary {
  @State words: Word[] = [];
  @State searchTerm: string = '';
  @State selectedCategory: string = 'all';
  @State showForm: boolean = false;
  @State editingWord: Word | null = null;
  @State isLoading: boolean = false;

  @State formWord: string = '';
  @State formPhonetic: string = '';
  @State formDefinition: string = '';
  @State formExample: string = '';
  @State formCategory: string = '四级';

  @State selectOptions: SelectOption[] = [];

  aboutToAppear() {
    // 1. 获取首页传来的参数
    const params = router.getParams() as Record<string, string>;
    if (params && params['keyword']) {
      this.searchTerm = params['keyword'];
      // 自动触发搜索逻辑（因为下面 loadData 会用到 this.searchTerm 进行过滤吗？
      // 注意：你的原始代码是在本地 filteredWords 中过滤的，所以只要设置了 searchTerm，列表就会自动更新）
    }

    this.loadData();
  }

  private async loadData() {
    this.isLoading = true;
    try {
      const httpRequest = http.createHttp();
      const url = `${AppConfig.BASE_URL}/Words/List`;
      console.info(`正在请求单词库: ${url}`);

      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 5000,
        readTimeout: 5000
      });

      if (response.responseCode === 200) {
        const res = JSON.parse(response.result as string) as WordsResponse;
        if (res.statusCode === 200 && res.data) {
          this.words = res.data;
          this.updateSelectOptions();
          this.saveWordsToPreferences();
          this.isLoading = false;
          return;
        }
      }
    } catch (error) {
      console.error(`网络请求失败: ${JSON.stringify(error)}`);
    }

    try {
      const prefs = await preferences.getPreferences(getContext(this), 'word_prefs');
      const storedWords = await prefs.get('words', '[]');
      this.words = JSON.parse(storedWords as string);
      this.updateSelectOptions();

      if (this.words.length === 0) {
        promptAction.showToast({ message: '暂无数据，请连接服务器', duration: 2000 });
      } else {
        promptAction.showToast({ message: '已加载本地缓存数据', duration: 2000 });
      }
    } catch (e) {
      console.error('本地缓存读取失败');
    } finally {
      this.isLoading = false;
    }
  }

  private updateSelectOptions() {
    const categories = new Set(this.words.map(w => w.category));
    const options: SelectOption[] = [{ value: '所有类别' }];
    categories.forEach(c => {
      // 过滤掉 undefined 或 null 的分类
      if (c) options.push({ value: c });
    });
    this.selectOptions = options;
  }

  private async saveWordsToPreferences() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'word_prefs');
      await prefs.put('words', JSON.stringify(this.words));
      await prefs.flush();
    } catch { }
  }

  private async saveWords() {
    await this.saveWordsToPreferences();
    this.updateSelectOptions();
  }

  private filteredWords(): Word[] {
    return this.words.filter(w =>
    (this.selectedCategory === 'all' || w.category === this.selectedCategory) &&
      (w.word.toLowerCase().includes(this.searchTerm.toLowerCase()) ||
      w.definition.toLowerCase().includes(this.searchTerm.toLowerCase()))
    );
  }

  private openForm(word?: Word) {
    if (word) {
      this.editingWord = word;
      this.formWord = word.word;
      this.formPhonetic = word.phonetic || '';
      this.formDefinition = word.definition;
      this.formExample = word.example || '';
      this.formCategory = word.category || '日常';
    } else {
      this.editingWord = null;
      this.formWord = '';
      this.formPhonetic = '';
      this.formDefinition = '';
      this.formExample = '';
      this.formCategory = '日常';
    }
    this.showForm = true;
  }

  private closeForm() {
    this.showForm = false;
    this.editingWord = null;
  }

  private async submitForm() {
    if (!this.formWord.trim() || !this.formDefinition.trim()) {
      try { promptAction.showToast({ message: '单词和释义不能为空', duration: 2000 }); } catch {}
      return;
    }

    if (this.editingWord) {
      const idx = this.words.findIndex(w => w.id === this.editingWord!.id);
      if (idx !== -1) {
        const updatedWord: Word = {
          id: this.words[idx].id,
          word: this.formWord.trim(),
          phonetic: this.formPhonetic.trim(),
          definition: this.formDefinition.trim(),
          example: this.formExample.trim(),
          category: this.formCategory,
          masteryLevel: this.words[idx].masteryLevel
        };
        this.words[idx] = updatedWord;
      }
      try { promptAction.showToast({ message: '单词已更新(本地)', duration: 2000 }); } catch {}
    } else {
      const newWord: Word = {
        id: Date.now().toString(),
        word: this.formWord.trim(),
        phonetic: this.formPhonetic.trim(),
        definition: this.formDefinition.trim(),
        example: this.formExample.trim(),
        category: this.formCategory,
        masteryLevel: 0
      };
      this.words.unshift(newWord); // 添加到开头
      try { promptAction.showToast({ message: '单词已添加(本地)', duration: 2000 }); } catch {}
    }

    await this.saveWords();
    this.closeForm();
  }

  private async deleteWord(word: Word) {
    try {
      const res = await promptAction.showDialog({
        title: '确认删除',
        message: `确定要删除单词 "${word.word}" 吗？`,
        buttons: [{ text: '取消', color: '#000000' }, { text: '删除', color: '#FF0000' }]
      });

      if (res.index === 1) {
        const idx = this.words.findIndex(w => w.id === word.id);
        if (idx !== -1) {
          this.words.splice(idx, 1);
          await this.saveWords();
          promptAction.showToast({ message: '删除成功(本地)', duration: 2000 });
        }
      }
    } catch { }
  }

  build() {
    Stack() {
      Column({ space: 12 }) {
        // 顶部栏
        Row() {
          Button() { Text('<').fontSize(24).fontWeight(FontWeight.Bold).fontColor('#333') }
          .onClick(() => router.back())
          .type(ButtonType.Normal).backgroundColor(Color.Transparent).width(40)

          Blank()
          Text('单词库管理').fontSize(20).fontWeight(FontWeight.Bold)
          Blank()

          Button() { Text('+').fontSize(28).fontWeight(FontWeight.Lighter).fontColor('#007AFF') }
          .onClick(() => this.openForm())
          .type(ButtonType.Normal).backgroundColor(Color.Transparent).width(40)
        }
        .width('100%').padding(12).backgroundColor(Color.White)

        // 搜索 + 分类
        Row({ space: 12 }) {
          Search({ value: this.searchTerm, placeholder: '搜索单词...' })
            .layoutWeight(1)
            .height(40)
            .onChange(v => this.searchTerm = v)

          Select(this.selectOptions)
            .width(100)
            .height(40)
            .value(this.selectedCategory === 'all' ? '全部分类' : this.selectedCategory)
            .onSelect((_index: number, value: string) => {
              if (value === '所有类别') {
                this.selectedCategory = 'all';
              } else {
                this.selectedCategory = value;
              }
            })
        }.padding({ left: 12, right: 12 })

        // 单词列表
        List({ space: 12 }) {
          if (this.isLoading) {
            ListItem() {
              Row() {
                LoadingProgress().width(24).height(24).margin({ right: 10 })
                Text('正在加载...').fontColor('#999')
              }.width('100%').justifyContent(FlexAlign.Center).padding(20)
            }
          } else if (this.filteredWords().length === 0) {
            ListItem() {
              Text('没有找到相关单词').width('100%').textAlign(TextAlign.Center).fontColor('#999').margin({top: 50})
            }
          }

          ForEach(this.filteredWords(), (w: Word) => {
            ListItem() {
              Column() {
                Row() {
                  Column({ space: 6 }) {
                    Text(w.word).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#333')

                    Text(w.definition)
                      .fontSize(14)
                      .fontColor('#666')
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })

                    // 标签显示分类和掌握度
                    Row({ space: 8 }) {
                      Text(w.category || '未分类')
                        .fontSize(10)
                        .fontColor('#007AFF')
                        .backgroundColor('#E3F2FD')
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(4)

                      Text(`掌握度 ${w.masteryLevel || 0}%`)
                        .fontSize(10)
                        .fontColor(w.masteryLevel === 100 ? '#4CAF50' : '#FF9800')
                        .backgroundColor(w.masteryLevel === 100 ? '#E8F5E9' : '#FFF3E0')
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(4)
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  // 操作按钮
                  Row({ space: 12 }) {
                    Image($r('app.media.edit_icon')) // 使用编辑图标，或换成文本 'Edit'
                      .width(20).height(20).fillColor('#999')
                      .onClick(() => this.openForm(w))

                    Image($r('app.media.delete_icon'))// 使用删除图标，或换成文本 'Del'
                      .width(20).height(20).fillColor('#FF3B30')
                      .onClick(() => this.deleteWord(w))
                  }
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
              }
              .width('100%')
              .padding(16)
              .backgroundColor('#FFFFFF')
              .borderRadius(12)
              .shadow({ radius: 5, color: '#05000000', offsetY: 2 })
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 12, right: 12 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F5F5')

      // 浮层表单 (保持原逻辑，微调样式)
      if (this.showForm) {
        Stack() {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#80000000') // 半透明遮罩
            .onClick(() => this.closeForm())

          Column({ space: 16 }) {
            Text(this.editingWord ? '编辑单词' : '添加新单词').fontSize(20).fontWeight(FontWeight.Bold)

            TextInput({ placeholder: '单词拼写', text: this.formWord }).onChange(v => this.formWord = v)
            TextInput({ placeholder: '音标（可选）', text: this.formPhonetic }).onChange(v => this.formPhonetic = v)
            TextArea({ placeholder: '中文释义', text: this.formDefinition }).onChange(v => this.formDefinition = v).height(80)

            // 分类选择
            Row() {
              Text('分类: ').margin({ right: 10 })
              Select([{ value: '日常' }, { value: '学习' }, { value: '工作' }, { value: '旅行' }, { value: '其他' }])
                .value(this.formCategory)
                .onSelect((_, v) => this.formCategory = v)
                .height(40)
                .backgroundColor('#F5F5F5')
                .borderRadius(8)
            }.width('100%')

            Row({ space: 16 }) {
              Button('取消').onClick(() => this.closeForm())
                .backgroundColor('#F5F5F5').fontColor('#666').layoutWeight(1)
              Button(this.editingWord ? '保存修改' : '立即添加').onClick(() => this.submitForm())
                .backgroundColor('#007AFF').layoutWeight(1)
            }
          }
          .width('90%')
          .padding(24)
          .backgroundColor(Color.White)
          .borderRadius(20)
        }
        .alignContent(Alignment.Center)
      }
    }
  }
}