/// 识谱课程内容（L1-L8）。
library;

class LessonSection {
  final String title;
  final String body;

  /// 演示音符（可试听），null = 无演示
  final List<int>? demoNotes;

  const LessonSection(this.title, this.body, {this.demoNotes});
}

class LessonQuiz {
  final String question;
  final List<String> options;
  final int answerIndex;

  const LessonQuiz(this.question, this.options, this.answerIndex);
}

class Lesson {
  final String code; // L1
  final String title;
  final List<LessonSection> sections;
  final List<LessonQuiz> quiz;

  const Lesson(this.code, this.title, this.sections, this.quiz);
}

const List<Lesson> kLessons = [
  Lesson('L1', '五线谱是什么', [
    LessonSection('五线四间',
        '五线谱由 5 条平行横线和 4 个间组成。从下往上数：第 1 线、第 2 线……第 5 线；线与线之间是间，同样从下往上数第 1 间到第 4 间。'),
    LessonSection('位置越高，音越高',
        '音符写在线上或间里。同一个音（如同为 C）写的位置越高，代表的音也越高。线间交替，每上一格就是移动到相邻的自然音。'),
  ], [
    LessonQuiz('五线谱一共有几条线？', ['4 条', '5 条', '6 条', '7 条'], 1),
    LessonQuiz('线和间加起来一共多少个位置？', ['8 个', '9 个', '10 个', '12 个'], 1),
    LessonQuiz('第 1 线在哪里？', ['最上面那条', '最下面那条', '中间那条', '随便哪条'], 1),
  ]),
  Lesson('L2', '高音谱号', [
    LessonSection('G 谱号',
        '高音谱号又叫 G 谱号，因为它从第二线（G 音）绕过去。这个螺旋圈的中心正对着第 2 线，告诉我们：第 2 线上的音是 G4。', demoNotes: [67]),
    LessonSection('确定基准',
        '有了谱号，5 条线上的音就都确定了：一线 E4、二线 G4、三线 B4、四线 D5、五线 F5。', demoNotes: [64, 67, 71, 74, 77]),
  ], [
    LessonQuiz('高音谱号的螺旋中心绕着哪条线？', ['第 1 线', '第 2 线', '第 3 线', '第 5 线'], 1),
    LessonQuiz('高音谱号下，第 2 线是什么音？', ['E4', 'G4', 'B4', 'D5'], 1),
    LessonQuiz('高音谱号的另一个名字是？', ['F 谱号', 'C 谱号', 'G 谱号', '低音谱号'], 2),
  ]),
  Lesson('L3', '高音谱号音位', [
    LessonSection('线上的音',
        '从下到上：一线 E4、二线 G4、三线 B4、四线 D5、五线 F5。可以按 E-G-B-D-F 记忆「 Everyday Good Boy Does Fine 」。', demoNotes: [64, 67, 71, 74, 77]),
    LessonSection('间里的音',
        '一间 F4、二间 A4、三间 C5、四间 E5，正好是 F-A-C-E。', demoNotes: [65, 69, 72, 76]),
    LessonSection('从下加一线开始',
        '高音谱表上中央 C（C4）写在五线下面的加线上，往上是 D4（下加一间）、E4（一线）……', demoNotes: [60, 62, 64]),
  ], [
    LessonQuiz('高音谱号三线（中线）是什么音？', ['A4', 'B4', 'C5', 'D5'], 1),
    LessonQuiz('二间是什么音？', ['F4', 'G4', 'A4', 'C5'], 2),
    LessonQuiz('F5 写在哪里？', ['第 3 线', '第 4 间', '第 5 线', '上加一线'], 2),
  ]),
  Lesson('L4', '低音谱号', [
    LessonSection('F 谱号',
        '低音谱号又叫 F 谱号。它的两个圆点夹住第 4 线，告诉我们：第 4 线上的音是 F3。', demoNotes: [53]),
    LessonSection('线上的音',
        '从下到上：一线 G2、二线 B2、三线 D3、四线 F3、五线 A3。', demoNotes: [43, 47, 50, 53, 57]),
    LessonSection('间的音',
        '一间 A2、二间 C3、三间 E3、四间 G3。低音谱表上中央 C 写在第五线上方的加线上。', demoNotes: [45, 48, 52, 55, 60]),
  ], [
    LessonQuiz('低音谱号的两个点夹住哪条线？', ['第 2 线', '第 3 线', '第 4 线', '第 5 线'], 2),
    LessonQuiz('低音谱号五线是什么音？', ['F3', 'G3', 'A3', 'C4'], 2),
    LessonQuiz('中央 C 在低音谱表哪里？', ['第 4 间', '五线上方加线', '第 5 线', '下加一线'], 1),
  ]),
  Lesson('L5', '加线', [
    LessonSection('什么是加线',
        '音太高或太低超出谱表时，用短横线临时加宽谱表：上加线在上、下加线在下。加线也要一个一个数，每条加线/加间都是一个音级。'),
    LessonSection('中央 C 的两个位置',
        '中央 C（C4）在高音谱表是下加一线，在低音谱表是上加一线——是同一个琴键！大谱表（两行谱表）中间正好夹着它。', demoNotes: [60, 60]),
    LessonSection('认读方法',
        '遇到加线别慌：从谱表最近的线开始，一线一间往外数，数到音符位置即可。'),
  ], [
    LessonQuiz('中央 C 在高音谱表的位置？', ['第 1 线', '第 1 间', '下加一线', '下加一间'], 2),
    LessonQuiz('中央 C 在低音谱表的位置？', ['第 5 线', '上加一线', '第 4 间', '上加一间'], 1),
    LessonQuiz('上加一线与上加一间的音相差多少？', ['半个音', '一个音级', '一个八度', '相同'], 1),
  ]),
  Lesson('L6', '音名与分组', [
    LessonSection('七个音名',
        '音乐里用 C D E F G A B 七个字母给音命名，循环往复。唱名是 Do Re Mi Fa Sol La Si。', demoNotes: [60, 62, 64, 65, 67, 69, 71, 72]),
    LessonSection('八度分组',
        '从 C 到高一个 C 是一个八度。中央 C 叫 C4；比它低的依次 C3、C2……高的 C5、C6。钢琴一共 88 键（A0 到 C8）。'),
    LessonSection('黑键分组',
        '每两个白键之间可能有黑键，黑键用升（#）或降（b）命名：C 与 D 之间的黑键叫 C# 或 Db。'),
  ], [
    LessonQuiz('「La」的音名是什么？', ['C', 'E', 'A', 'B'], 2),
    LessonQuiz('中央 C 的规范名称？', ['C3', 'C4', 'C5', 'Do'], 1),
    LessonQuiz('C# 和 Db 是什么关系？', ['不同的键', '同一个键（等音）', '相邻的键', '八度关系'], 1),
  ]),
  Lesson('L7', '变音记号', [
    LessonSection('升号 #',
        '写在音符前面，把该音升高半音。如 F# 就是 F 右边的黑键。', demoNotes: [65, 66]),
    LessonSection('降号 b 与还原号',
        '降号把音降低半音（Bb 是 B 左边的黑键）；还原号 ♮ 撤销之前的升降，回到白键本音。', demoNotes: [71, 70]),
    LessonSection('调号里的升降',
        '升降号也可以写在谱号后面（调号），对全曲所有同名的音生效。比如 G 大调的调号是 F#。'),
  ], [
    LessonQuiz('F# 的位置？', ['F 左边的黑键', 'F 右边的黑键', 'F 本身', 'G 本身'], 1),
    LessonQuiz('Bb 和哪个音是同一个键？', ['A#', 'C#', 'G#', 'F#'], 0),
    LessonQuiz('还原号 ♮ 的作用？', ['升高半音', '降低半音', '取消升降', '升高八度'], 2),
  ]),
  Lesson('L8', '拍子与符干', [
    LessonSection('常见音符',
        '全音符 4 拍（空心无符干）、二分音符 2 拍（空心有符干）、四分音符 1 拍（实心）、八分音符半拍（带符尾）。', demoNotes: [60]),
    LessonSection('符干方向',
        '音符低于谱表中线时符干朝上（画在符头右侧），高于中线时朝下（画在符头左侧）。这是为了美观，不影响音高。'),
    LessonSection('拍号',
        '拍号是分数：上面的数字表示每小节几拍，下面的表示以几分音符为一拍。4/4 即每小节 4 个四分音符。'),
  ], [
    LessonQuiz('二分音符几拍？', ['1 拍', '2 拍', '3 拍', '4 拍'], 1),
    LessonQuiz('八分音符的标志？', ['无符干', '空心符头', '符尾', '双符尾'], 2),
    LessonQuiz('4/4 的意思？', ['每小节 4 个八分音符', '每小节 4 个四分音符', '四分音符 4 拍长', '每小节 2 拍'], 1),
  ]),
];
