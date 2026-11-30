(async () => {
  const START = 1;
  const YEARS = [2014, 2015, 2016, 2017, 2018, 2019, 2020, 2021, 2022, 2023];
  const SITES = [
    { key: 'neimenggu', lat: 40.38, lon: 111.82 },
    { key: 'gansu',     lat: 35.73, lon: 107.64 },
    { key: 'ningxia',   lat: 37.51, lon: 105.19 },
    { key: 'guizhou',   lat: 26.40, lon: 106.38 },
  ];
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const jobs = [];
  for (const y of YEARS) for (const s of SITES) for (const t of ['wind', 'pv']) jobs.push({ y, s, t });
  for (let n = START; n <= jobs.length; n++) {
    const { y, s, t } = jobs[n - 1];
    let q = `lat=${s.lat}&lon=${s.lon}&date_from=${y}-01-01&date_to=${y}-12-31&dataset=merra2&capacity=1&format=csv`;
    q += t === 'pv'
      ? `&system_loss=0.1&tracking=0&tilt=${Math.round(s.lat)}&azim=180`
      : `&height=100&turbine=Vestas+V90+2000`;
    const name = `${t}_${s.key}_${y}.csv`;
    let ok = false;
    for (let a = 1; a <= 4 && !ok; a++) {
      try {
        const r = await fetch(`/api/data/${t}?${q}`, { credentials: 'include' });
        const txt = await r.text();
        if (r.ok && txt.length > 50000) {
          const el = document.createElement('a');
          el.href = URL.createObjectURL(new Blob([txt], { type: 'text/csv' }));
          el.download = name;
          document.body.appendChild(el); el.click(); el.remove();
          console.log(`[${n}/${jobs.length}] ${name} 完成`);
          ok = true;
        } else {
          console.log(`[${n}/${jobs.length}] ${name} 失败(状态${r.status}), ${r.status === 429 ? '限速, 等10分钟' : '30秒后重试'}`);
          await sleep(r.status === 429 ? 600000 : 30000);
        }
      } catch (e) {
        console.log(`[${n}/${jobs.length}] ${name} 出错: ${e}, 30秒后重试`);
        await sleep(30000);
      }
    }
    if (!ok) console.log(`[${n}/${jobs.length}] ${name} 多次失败, 已跳过, 稍后可用 START=${n} 单独补下`);
    if (n < jobs.length) await sleep(75000);
  }
  console.log('全部结束。把下载文件夹里的 80 个 csv 移到 robustness\\weather\\raw\\ , 然后在 MATLAB 运行 import_ninja_weather');
})();
