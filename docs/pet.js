'use strict';

// The browser never receives local machine activity. Only the packaged demo poses are used.
(() => {
  const get = id => document.getElementById(id);
  const mediaVersion = new URL(document.currentScript.src).search;
  const scene = get('scenes'), poster = get('poster'), animated = get('animated');
  const tour = get('tour'), motion = get('motion'), lang = get('lang');
  const scenes = [
    ['running', '工作中', 'Working', 'Chat 在回复，或 Code 正忙，我就翻书。', 'I read while Chat replies or Code works.'],
    ['input', '等输入', 'Input', '有个问题等你回，去 Code 页看看吧。', 'Code has a question for you.'],
    ['approval', '待审批', 'Approval', '请回 Claude 审批，我只能提醒你。', 'Review in Claude. I can only remind you.'],
    ['done', '模拟收工', 'Demo success', '只在演示里打勾。空闲不代表成功。', 'Demo only. Idle never means success.'],
    ['idle', '待机', 'Ready', '合上本子，安静陪你一会儿。', 'Notebook closed. I’ll be right here.'],
    ['failed', '任务出错', 'Error', '这次没跑通，先看看出了什么问题。', 'Something went wrong. Check the task.'],
    ['interrupted', '已中断', 'Stopped', '这一轮停下了，等你决定下一步。', 'This run stopped. I’ll wait for you.'],
    ['offline', '已断连', 'Offline', '暂时失去联系，结果还不知道。', 'Connection lost. The result is unknown.'],
    ['unknown', '无数据', 'No data', '没有可靠的信号，先不猜进度。', 'No verified signal. No guessing.']
  ];
  // Seconds and scene index from mac/Rehearsal.swift.
  const steps = [
    [0, 0], [4, 1], [6.6, 0], [9.8, 2], [12.8, 0], [16, 3], [19, 4], [21, 0],
    [23.5, 5], [26, 0], [28.5, 6], [31, 0], [33.5, 7], [36, 8], [39, 4]
  ];
  const strings = [...document.querySelectorAll('[data-en]')].map(node => [node, node.textContent]);
  const labels = [...document.querySelectorAll('[data-label]')].map(node => [node, node.getAttribute('aria-label')]);
  const preferred = new URLSearchParams(location.search).get('lang');
  let en = preferred === 'en' || (preferred !== 'zh' && !navigator.language.toLowerCase().startsWith('zh'));
  const pick = (zh, english) => en ? english : zh;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  let still = reduce.matches, index = 0, timer = 0;
  let loading = 0;

  function updateButtons() {
    tour.setAttribute('aria-pressed', String(!!timer));
    tour.querySelector('span').textContent = timer ? pick('停止演示', 'Stop tour') : pick('看 39 秒演示', 'Play 39s tour');
    motion.setAttribute('aria-pressed', String(still));
    motion.setAttribute('aria-label', still ? pick('开启动画', 'Enable motion') : pick('暂停动画', 'Pause motion'));
    motion.title = motion.getAttribute('aria-label');
  }

  function describe() {
    const item = scenes[index];
    scene.selectedIndex = index;
    poster.alt = pick(item[1], item[2]) + ' · ' + pick(item[3], item[4]);
    get('hint').textContent = pick(item[3], item[4]);
    get('counter').textContent = '0' + (index + 1) + ' / 09';
    updateButtons();
  }

  function show(next) {
    index = (next + scenes.length) % scenes.length;
    describe();
    const path = 'media/' + scenes[index][0];
    const token = ++loading;
    // Browsers can keep a previous bitmap visible while replacing src.
    // Clear it immediately so a demo check can never carry into an error.
    poster.style.visibility = 'hidden';
    animated.hidden = true;
    animated.removeAttribute('src');
    poster.onload = () => {
      if (token === loading && animated.hidden && poster.naturalWidth) {
        poster.style.visibility = 'visible';
      }
    };
    const keyframe = path + '-still.webp' + mediaVersion;
    if (poster.getAttribute('src') === keyframe && poster.complete) poster.onload();
    else poster.src = keyframe;
    if (!still) {
      animated.onload = () => {
        if (token !== loading || !animated.naturalWidth) return;
        animated.hidden = false;
        poster.style.visibility = 'hidden';
      };
      animated.src = path + '.webp' + mediaVersion;
    }
  }

  function language() {
    document.documentElement.lang = pick('zh-Hans', 'en');
    document.title = pick('小橘团 · Claude Chat 和 Code 的 Mac 桌宠', 'XiaoJuTuan · A Mac pet for Claude Chat and Code');
    lang.textContent = pick('English', '中文');
    lang.lang = pick('en', 'zh-Hans');
    for (const [node, zh] of strings) node.textContent = pick(zh, node.dataset.en);
    for (const [node, zh] of labels) node.setAttribute('aria-label', pick(zh, node.dataset.label));
    scene.replaceChildren(...scenes.map(([name, zh, english]) => new Option(pick(zh, english), name)));
    const panel = get('panel');
    panel.src = pick('media/panel-zh.png', 'media/panel-en.png') + mediaVersion;
    panel.alt = pick('小窗示例，Chat 回复中，Code 已接入，CPU 24%，内存 61%', 'Sample panel. Chat replying, Code linked, CPU 24%, RAM 61%.');
    describe();
  }

  function stop() {
    clearTimeout(timer);
    timer = 0;
    updateButtons();
  }

  function manual(i) {
    stop();
    show(i);
  }

  lang.onclick = () => {
    en = !en;
    language();
    if (location.protocol.startsWith('http')) {
      const url = new URL(location.href);
      url.searchParams.set('lang', pick('zh', 'en'));
      history.replaceState(null, '', url);
    }
  };
  get('prev').onclick = () => manual(index - 1);
  get('next').onclick = () => manual(index + 1);
  scene.onchange = () => manual(scene.selectedIndex);
  motion.onclick = () => {
    still = !still;
    manual(index);
  };
  reduce.addEventListener('change', () => {
    still = reduce.matches;
    manual(index);
  });
  tour.onclick = () => {
    if (timer) {
      stop();
      return;
    }
    const start = performance.now();
    function advance() {
      const elapsed = (performance.now() - start) / 1000;
      const next = steps.findIndex(([at]) => at > elapsed);
      if (next === -1) {
        manual(steps[steps.length - 1][1]);
        return;
      }
      timer = setTimeout(advance, Math.max(1, (steps[next][0] - elapsed) * 1000));
      show(steps[next - 1][1]);
    }
    advance();
    if (matchMedia('(max-width: 830px)').matches) get('demo').scrollIntoView({block: 'center'});
  };
  for (const el of [lang, tour, motion, document.querySelector('.controls')]) el.hidden = false;
  language();
  show(0);
})();
