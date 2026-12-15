import '../models/learning_models.dart';
import '../models/progress_models.dart';

const exampleProgramId = 'city-photo';
const exampleProgramName = '城市摄影入门';

/// Only used for a fresh archive or when the user explicitly adds an example.
Program buildExampleProgram({String id = exampleProgramId}) => Program(
  id: id,
  name: exampleProgramName,
  subtitle: '街角观察 · 照片编排 · 个人影集',
  description: '带上手机，沿着一条熟悉的街道走一圈。从一扇窗的光影开始，最后做一本六张照片的小影集。',
  colorValue: 0xFF0F7651,
  isBuiltIn: true,
  stages: const [
    Stage(
      id: 'stage-1',
      order: 1,
      name: '街角观察',
      focus: '先看清光从哪里来，再决定站在哪里、什么时候拍。',
      result: '在同一个街角拍出远景、中景和细节三张照片。',
      items: [
        CourseItem(
          id: 'light',
          title: '观察光线',
          kind: '拍摄练习',
          level: '入门',
          url: 'https://commons.wikimedia.org/wiki/Category:Shadows',
          summary: '用窗边的一件小物体，观察光的方向怎样改变画面。',
          sections: ['明暗对比', '侧光与逆光', '影子与留白', '对比选片'],
          core: '观察亮部、暗部和投影的边缘。',
          optional: '在不同天气下重复拍摄。',
          defer: '先用手机的自动模式，晚些再尝试手动曝光。',
          practice: '选出两张差别最大的照片，用一句话说出光线改变了什么。',
          lectures: [
            LectureTask(
              id: 'light-1',
              title: '同一扇窗的两种光线',
              focus: '把一只杯子放在窗边，先拍一张，再拉上薄窗帘拍一张。保持机位不动，比较杯子投影的边缘。',
            ),
            LectureTask(
              id: 'light-2',
              title: '改变光线的方向',
              focus: '沿着桌边移动，让窗户分别出现在杯子侧面和背后。比较哪张照片更能看清杯子的轮廓。',
            ),
            LectureTask(
              id: 'light-3',
              title: '给光影留出空间',
              focus: '试着把杯子放在画面一侧，让影子完整地落在另一侧。再靠近一点，观察切掉影子后的变化。',
            ),
            LectureTask(
              id: 'light-4',
              title: '挑出最清楚的一张',
              focus: '把照片缩小到相册缩略图大小。选一张最容易看清杯子和影子关系的照片，记下拍摄位置。',
            ),
          ],
        ),
        CourseItem(
          id: 'framing',
          title: '构图与取景',
          kind: '拍摄练习',
          level: '入门',
          prerequisites: ['light'],
          core: '观察主体在画面中的大小和位置，检查四条边。',
          practice: '在同一处拍摄远、中、近三个景别，比较每张照片交代的信息。',
          lectures: [
            LectureTask(
              id: 'framing-1',
              title: '交代环境',
              focus: '站在街边，把路口和周围的店铺一起拍进去，让人看清地点。',
            ),
            LectureTask(
              id: 'framing-2',
              title: '找出主体',
              focus: '走近一块招牌或一扇门，让它成为第一眼看到的东西。',
            ),
            LectureTask(
              id: 'framing-3',
              title: '检查画面边缘',
              focus: '拍一处门把手或墙面纹理。检查四角，移动半步避开抢眼的杂物。',
            ),
          ],
        ),
        CourseItem(
          id: 'timing',
          title: '等待时机',
          kind: '拍摄练习',
          level: '入门',
          prerequisites: ['light'],
          core: '固定取景范围，比较不同瞬间的变化。',
          practice: '在同一个位置拍三张照片，挑出最能表现变化的一张。',
          lectures: [
            LectureTask(
              id: 'timing-1',
              title: '先拍一张静景',
              focus: '选定一面有树影的墙，记住画面四角的参照物，拍一张留作对照。',
            ),
            LectureTask(
              id: 'timing-2',
              title: '等影子移动',
              focus: '等风吹动树叶时再拍两张，观察影子的形状和疏密。',
            ),
          ],
        ),
        ProjectItem(
          id: 'corner',
          title: '街角三联照',
          level: '入门',
          goal: '用三张照片带读者从一条街走到一个细节。',
          stack: ['手机相机', '相册'],
          prerequisites: ['light', 'framing', 'timing'],
          acceptance: '三张照片能看出是同一地点，分别呈现环境、主体和细节。',
          steps: [
            ProjectStep(
              id: 'corner-1',
              title: '选定一个街角',
              action: '找一处同时有建筑、标志物和细节的街角，选定贯穿三张照片的颜色或形状。',
              acceptance: '能指出三张照片中将会重复出现的线索。',
            ),
            ProjectStep(
              id: 'corner-2',
              title: '拍下三种景别',
              action: '先拍整条街，再靠近主体，最后拍一个局部。每个景别至少留两张备选。',
              acceptance: '相册中至少有六张候选照片，三种景别各有两张。',
            ),
            ProjectStep(
              id: 'corner-3',
              title: '并排比较',
              action: '每个景别挑选一张，按远、中、近排好。',
              acceptance: '遮住标题后，仍能从三张照片中辨认出共同线索。',
            ),
          ],
        ),
      ],
    ),
    Stage(
      id: 'stage-2',
      order: 2,
      name: '照片编排',
      focus: '选择、排序和补拍，让相邻照片互相呼应。',
      result: '一组有开头和结尾的六张街景照片。',
      items: [
        CourseItem(
          id: 'editing',
          title: '照片的筛选与排序',
          level: '入门',
          kind: '选片练习',
          url: 'https://commons.wikimedia.org/wiki/Category:Street_photography',
          prerequisites: ['corner'],
          core: '用不同的景别和重复的线索安排照片顺序。',
          practice: '用同一批照片排出两个不同的开头，比较阅读感受。',
          lectures: [
            LectureTask(
              id: 'editing-1',
              title: '初选照片',
              focus: '把三联照和备选照片放进一个新相册，给每张照片写一个关键词。',
            ),
            LectureTask(
              id: 'editing-2',
              title: '调整叙事顺序',
              focus: '先按行走顺序排一次，再按明暗关系排一次，选出更自然的一版。',
            ),
            LectureTask(
              id: 'editing-3',
              title: '删掉重复画面',
              focus: '找出表达同一件事的两张照片，试着在选片相册中只保留其中一张。保留原始文件。',
            ),
          ],
        ),
        CourseItem(
          id: 'pairing',
          title: '寻找画面之间的呼应',
          kind: '选片练习',
          level: '入门',
          isOptional: true,
          prerequisites: ['editing'],
          core: '比较两张照片中相似的颜色、形状或动作。',
          practice: '做一组双联照，用相似的元素把两个地点连起来。',
          lectures: [
            LectureTask(
              id: 'pairing-1',
              title: '找到相同的形状',
              focus: '例如把圆形门牌和自行车车轮放在一起，看两张照片能否自然衔接。',
            ),
            LectureTask(
              id: 'pairing-2',
              title: '试试反差',
              focus: '把明亮和昏暗的画面放在一起，看看哪一张更适合放在前面。',
            ),
          ],
        ),
        ProjectItem(
          id: 'walk',
          title: '一条街的六个瞬间',
          level: '入门',
          prerequisites: ['editing'],
          stack: ['相册', '备忘录'],
          goal: '把第一次拍的三联照扩展成一段完整的散步记录。',
          acceptance: '六张照片各有作用，顺序清楚，首尾有呼应。',
          steps: [
            ProjectStep(
              id: 'walk-1',
              title: '列一张补拍清单',
              action: '看看三联照之间还缺哪些过渡画面，列出三个想补拍的场景。',
              acceptance: '每个场景都注明要连接哪两幅画面。',
            ),
            ProjectStep(
              id: 'walk-2',
              title: '重走这条街',
              action: '按清单补拍，留下最合适的三张，插入原来的照片之间。',
              acceptance: '新相册里一共有六张照片。',
            ),
            ProjectStep(
              id: 'walk-3',
              title: '检验顺序',
              action: '从头翻到尾，再倒过来看一次，调整不顺畅的地方。',
              acceptance: '能说出第一张和最后一张之间的联系。',
            ),
          ],
        ),
      ],
    ),
    Stage(
      id: 'stage-3',
      order: 3,
      name: '制作个人影集',
      focus: '用标题和简短文字补充照片里看不到的信息。',
      result: '一本可以离线翻阅的六页小影集。',
      items: [
        CourseItem(
          id: 'captions',
          title: '给照片配文字',
          kind: '写作练习',
          level: '入门',
          prerequisites: ['walk'],
          core: '选择一个具体的标题，用简短的文字补足声音、气味或时间线索。',
          practice: '选两张照片，各写一句画面本身没有交代的事情。',
          lectures: [
            LectureTask(
              id: 'captions-1',
              title: '给散步起个名字',
              focus: '从照片中选一个反复出现的细节，把它写进标题。',
            ),
            LectureTask(
              id: 'captions-2',
              title: '写下画面之外的事',
              focus: '回忆当时听到的声音或闻到的气味，为其中两张照片各写一句话。',
            ),
          ],
        ),
        ProjectItem(
          id: 'album',
          title: '我的第一本街景影集',
          level: '入门',
          prerequisites: ['walk', 'captions'],
          stack: ['演示文稿', 'PDF'],
          goal: '把六张照片排成一本便于在手机上阅读的小影集。',
          acceptance: '导出六页 PDF，画面清晰，标题和图注在手机上可以直接读清。',
          steps: [
            ProjectStep(
              id: 'album-1',
              title: '排好六页照片',
              action: '新建六页空白文稿，每页放一张照片。第一页加上影集标题。',
              acceptance: '每页只有一张照片，图片保持原来的比例。',
            ),
            ProjectStep(
              id: 'album-2',
              title: '加入图注',
              action: '把写好的两句图注分别放在对应的照片下方，统一页边距。',
              acceptance: '图注和照片一一对应，文字没有遮挡主体。',
            ),
            ProjectStep(
              id: 'album-3',
              title: '在手机上试读',
              action: '导出 PDF，在手机上完整翻阅一遍，检查顺序、裁切和文字大小。',
              acceptance: '六页均可打开，文字清楚，首尾顺序正确。',
            ),
          ],
        ),
      ],
    ),
  ],
);

WaymarkStore buildExampleStore() => WaymarkStore(
  activeProgramId: exampleProgramId,
  programs: [buildExampleProgram()],
  progressByProgram: const {exampleProgramId: ProgramProgress()},
);
