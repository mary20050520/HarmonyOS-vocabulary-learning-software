import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { LocalDataService } from '../common/LocalDataService';

interface Word {
  id: string;
  word: string;
  phonetic?: string;
  definition: string;
  example?: string;
  category: string;
  masteryLevel: number;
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
  @State visibleCount: number = 30;
  @State totalFiltered: number = 0;
  private allWords: Word[] = [];
  private filterResult: Word[] = [];

  @State formWord: string = '';
  @State formPhonetic: string = '';
  @State formDefinition: string = '';
  @State formExample: string = '';
  @State formCategory: string = '';

  @State selectOptions: SelectOption[] = [];
  @State sourceLabel: string = '-';
  @State syncAtLabel: string = '-';

  aboutToAppear() {
    const params = router.getParams() as Record<string, string>;
    if (params && params['keyword']) {
      this.searchTerm = params['keyword'];
    }
    this.loadData();
  }

  private async loadData() {
    this.isLoading = true;
    try {
      this.allWords = await LocalDataService.getWords(getContext(this)) as Word[];
      this.updateSelectOptions();
      this.applyFilter();
      await this.loadCacheMeta();
    } catch (e) {
      promptAction.showToast({ message: '词库加载失败' });
    } finally {
      this.isLoading = false;
    }
  }

  private applyFilter() {
    this.filterResult = this.allWords.filter(w =>
      (this.selectedCategory === 'all' || w.category === this.selectedCategory) &&
      (w.word.toLowerCase().includes(this.searchTerm.toLowerCase()) ||
        w.definition.toLowerCase().includes(this.searchTerm.toLowerCase()))
    );
    this.totalFiltered = this.filterResult.length;
    this.words = this.filterResult.slice(0, Math.min(this.visibleCount, this.totalFiltered));
  }

  private loadMore() {
    this.visibleCount += 30;
    this.words = this.filterResult.slice(0, Math.min(this.visibleCount, this.totalFiltered));
  }

  private updateSelectOptions() {
    this.selectOptions = [
      { value: '所有类别' },
      { value: '四级' },
      { value: '六级' },
      { value: '雅思' }
    ];
  }

  private async saveWords() {
    try {
      await LocalDataService.saveWords(getContext(this), this.allWords);
      this.updateSelectOptions();
      this.applyFilter();
      await this.loadCacheMeta();
    } catch (e) {
    }
  }

  private async loadCacheMeta() {
    try {
      const meta = await LocalDataService.getWordCacheMeta(getContext(this));
      if (meta.source === 'api') {
        this.sourceLabel = '云端下载';
      } else if (meta.source === 'cache') {
        this.sourceLabel = '本地缓存';
      } else if (meta.source === 'seed') {
        this.sourceLabel = '内置词库';
      } else {
        this.sourceLabel = '未初始化';
      }
      this.syncAtLabel = meta.lastSyncAt && meta.lastSyncAt.length > 0 ? meta.lastSyncAt : '-';
    } catch (e) {
      this.sourceLabel = '-';
      this.syncAtLabel = '-';
    }
  }

  private async clearWordCache() {
    try {
      const res = await promptAction.showDialog({
        title: '删除词库缓存',
        message: '确认删除本地缓存词库？删除后将按网络状态重新加载。',
        buttons: [
          { text: '取消', color: '#999999' },
          { text: '删除', color: '#FF3B30' }
        ]
      });
      if (res.index !== 1) {
        return;
      }
      await LocalDataService.clearWordCache(getContext(this));
      promptAction.showToast({ message: '词库缓存已删除' });
      await this.loadData();
    } catch (e) {
    }
  }

  private openForm(word?: Word) {
    if (word) {
      this.editingWord = word;
      this.formWord = word.word;
      this.formPhonetic = word.phonetic || '';
      this.formDefinition = word.definition;
      this.formExample = word.example || '';
      this.formCategory = word.category || '';
    } else {
      this.editingWord = null;
      this.formWord = '';
      this.formPhonetic = '';
      this.formDefinition = '';
      this.formExample = '';
      this.formCategory = '';
    }
    this.showForm = true;
  }

  private closeForm() {
    this.showForm = false;
    this.editingWord = null;
  }

  private async submitForm() {
    if (!this.formWord.trim()) {
      try { promptAction.showToast({ message: '请输入单词拼写', duration: 2000 }); } catch (e) {}
      return;
    }
    if (!this.formDefinition.trim()) {
      try { promptAction.showToast({ message: '释义不能为空，请手动输入', duration: 2000 }); } catch (e) {}
      return;
    }

    if (this.editingWord) {
      const idx = this.allWords.findIndex(w => w.id === this.editingWord!.id);
      if (idx !== -1) {
        const updatedWord: Word = {
          id: this.allWords[idx].id,
          word: this.formWord.trim(),
          phonetic: this.formPhonetic.trim(),
          definition: this.formDefinition.trim(),
          example: this.formExample.trim(),
          category: this.formCategory || '高频',
          masteryLevel: this.allWords[idx].masteryLevel
        };
        this.allWords[idx] = updatedWord;
      }
      try { promptAction.showToast({ message: '单词已更新(本地)', duration: 2000 }); } catch (e) {}
    } else {
      const newWord: Word = {
        id: Date.now().toString(),
        word: this.formWord.trim(),
        phonetic: this.formPhonetic.trim(),
        definition: this.formDefinition.trim(),
        example: this.formExample.trim(),
        category: this.formCategory || '高频',
        masteryLevel: 0
      };
      this.allWords.unshift(newWord);
      try { promptAction.showToast({ message: '单词已添加(本地)', duration: 2000 }); } catch (e) {}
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
        const idx = this.allWords.findIndex(w => w.id === word.id);
        if (idx !== -1) {
          this.allWords.splice(idx, 1);
          await this.saveWords();
          promptAction.showToast({ message: '删除成功(本地)', duration: 2000 });
        }
      }
    } catch (e) {
    }
  }

  build() {
    Stack() {
      Column({ space: 12 }) {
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

        Row({ space: 8 }) {
          Button('删除缓存')
            .height(34)
            .width(112)
            .fontSize(13)
            .backgroundColor('#FFF1F0')
            .fontColor('#D9363E')
            .onClick(() => this.clearWordCache())

          Text('已内置词库：四级/六级/雅思')
            .layoutWeight(1)
            .fontSize(12)
            .fontColor('#666')
            .textAlign(TextAlign.End)
        }
        .padding({ left: 12, right: 12 })

        Row() {
          Text(`词库来源: ${this.sourceLabel}`).fontSize(11).fontColor('#666')
          Blank()
          Text(`最近同步: ${this.syncAtLabel}`).fontSize(11).fontColor('#999')
        }
        .width('100%')
        .padding({ left: 12, right: 12 })

        Row({ space: 12 }) {
          Search({ value: this.searchTerm, placeholder: '搜索单词...' })
            .layoutWeight(1)
            .height(40)
            .onChange(v => {
              this.searchTerm = v;
              this.visibleCount = 30;
              this.applyFilter();
            })

          Select(this.selectOptions)
            .width(100)
            .height(40)
            .value(this.selectedCategory === 'all' ? '所有类别' : this.selectedCategory)
            .onSelect((_index: number, value: string) => {
              this.selectedCategory = value === '所有类别' ? 'all' : value;
              this.visibleCount = 30;
              this.applyFilter();
            })
        }.padding({ left: 12, right: 12 })

        List({ space: 12 }) {
          if (this.isLoading) {
            ListItem() {
              Row() {
                LoadingProgress().width(24).height(24).margin({ right: 10 })
                Text('正在加载...').fontColor('#999')
              }.width('100%').justifyContent(FlexAlign.Center).padding(20)
            }
          } else if (this.words.length === 0) {
            ListItem() {
              Text('没有找到相关单词').width('100%').textAlign(TextAlign.Center).fontColor('#999').margin({top: 50})
            }
          }

          ForEach(this.words, (w: Word) => {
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

                  Row({ space: 12 }) {
                    Image($r('app.media.edit_icon'))
                      .width(20).height(20).fillColor('#999')
                      .onClick(() => this.openForm(w))

                    Image($r('app.media.delete_icon'))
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

          if (this.words.length < this.totalFiltered) {
            ListItem() {
              Row() {
                Text(`显示 ${this.words.length} / ${this.totalFiltered}，点击加载更多`)
                  .fontSize(12)
                  .fontColor('#007AFF')
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding(14)
              .onClick(() => this.loadMore())
            }
          }
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 12, right: 12 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F5F5')

      if (this.showForm) {
        Stack() {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#80000000')
            .onClick(() => this.closeForm())

          Column({ space: 16 }) {
            Text(this.editingWord ? '编辑单词' : '添加新单词').fontSize(20).fontWeight(FontWeight.Bold)

            Row({ space: 8 }) {
              TextInput({ placeholder: '单词拼写', text: this.formWord })
                .onChange(v => this.formWord = v)
                .layoutWeight(1)
            }
            TextInput({ placeholder: '音标（可选）', text: this.formPhonetic }).onChange(v => this.formPhonetic = v)
            TextInput({ placeholder: '例句（可选）', text: this.formExample }).onChange(v => this.formExample = v)
            TextArea({ placeholder: '中文释义', text: this.formDefinition }).onChange(v => this.formDefinition = v).height(80)

            Row() {
              Text('分类: ').margin({ right: 10 })
              Select([{ value: '高频' }, { value: '学习' }, { value: '工作' }, { value: '日常' }, { value: '其他' }])
                .value(this.formCategory || '高频')
                .onSelect((_: number, v: string) => this.formCategory = v)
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
