enum MediaType {
  video(label: '视频'),
  audio(label: '音声'),
  image(label: '图片'),
  manga(label: '漫画');

  const MediaType({required this.label});

  final String label;
}
