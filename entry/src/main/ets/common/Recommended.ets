import { RepoSummary } from './Types';

/**
 * 内置推荐清单（均为公开可匿名访问的仓库，可离线展示）
 */
export const RECOMMENDED_MODELS: RepoSummary[] = [
  {
    namespace: 'Qwen', name: 'Qwen2.5-0.5B-Instruct', kind: 'model',
    chineseName: '千问2.5-0.5B-Instruct', description: '小体积中文对话模型，适合端侧试用',
    downloads: 16770450, license: 'apache-2.0', size: 988097824
  },
  {
    namespace: 'Qwen', name: 'Qwen2.5-7B-Instruct', kind: 'model',
    chineseName: '千问2.5-7B-Instruct', description: '7B 通用对话模型，支持长文本',
    downloads: 7481159, license: 'apache-2.0', size: 15231234560
  },
  {
    namespace: 'Qwen', name: 'Qwen2-VL-7B-Instruct', kind: 'model',
    chineseName: '千问2-VL-7B-Instruct', description: '视觉语言理解模型',
    downloads: 1023048, license: 'apache-2.0', size: 16542871552
  },
  {
    namespace: 'deepseek-ai', name: 'DeepSeek-R1-Distill-Qwen-1.5B', kind: 'model',
    chineseName: 'DeepSeek R1 蒸馏 1.5B', description: '推理能力蒸馏小模型',
    downloads: 2473361, license: 'mit', size: 3550000000
  },
  {
    namespace: 'AI-ModelScope', name: 'stable-diffusion-v1-5', kind: 'model',
    chineseName: 'Stable Diffusion v1.5', description: '经典文生图权重，含 ckpt 大文件',
    downloads: 476459, license: 'creativeml-openrail-m', size: 4265380512
  },
  {
    namespace: 'iic', name: 'CosyVoice-300M', kind: 'model',
    chineseName: 'CosyVoice 语音生成', description: '语音合成与音色克隆',
    downloads: 1995535, license: 'Apache License 2.0', size: 1200000000
  },
  {
    namespace: 'AI-ModelScope', name: 'whisper-large-v3', kind: 'model',
    chineseName: 'Whisper large-v3', description: '多语言语音识别',
    downloads: 195705, license: 'apache-2.0', size: 3200000000
  },
  {
    namespace: 'damo', name: 'nlp_structbert_sentiment-classification_chinese-base', kind: 'model',
    chineseName: 'StructBERT 情感分类', description: '中文情感分类小模型（数百 MB 级）',
    downloads: 730290, license: 'Apache License 2.0', size: 400000000
  }
];

export const RECOMMENDED_DATASETS: RepoSummary[] = [
  {
    namespace: 'modelscope', name: 'gsm8k', kind: 'dataset',
    chineseName: 'GSM8K 数学应用题', description: '小学数学应用题数据集，体积很小适合试下载',
    downloads: 550629, license: 'Apache License 2.0', size: 6313
  },
  {
    namespace: 'modelscope', name: 'clue', kind: 'dataset',
    chineseName: 'CLUE 中文数据集', description: '中文语言理解评测集合',
    downloads: 64826, license: 'unknown', size: 59599
  },
  {
    namespace: 'AI-ModelScope', name: 'blossom-math-v2', kind: 'dataset',
    chineseName: 'Blossom Math v2', description: '中文数学推理指令数据',
    downloads: 45509, license: 'Apache License 2.0', size: 5364234
  },
  {
    namespace: 'modelscope', name: 'coco_2014_caption', kind: 'dataset',
    chineseName: 'COCO 图像描述（2014）', description: '图像描述任务标注数据',
    downloads: 94938, license: 'Apache License 2.0', size: 7742
  },
  {
    namespace: 'PAI', name: 'COCO2017', kind: 'dataset',
    chineseName: 'COCO2017', description: '官方 COCO2017（约 20GB，注意流量）',
    downloads: 326760, license: 'Apache License 2.0', size: 20405357510
  },
  {
    namespace: 'anyforge', name: 'coco-2017', kind: 'dataset',
    chineseName: 'coco-2017', description: 'COCO2017 镜像版本（约 20GB）',
    downloads: 39664, license: 'Apache License 2.0', size: 20405361181
  }
];
