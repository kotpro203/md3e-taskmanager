# M3 Expressive Task Manager

Компактный системный монитор (плазмоид) для KDE Plasma 6 в стиле Material 3 Expressive.

## Возможности
- Квадратные карточки **CPU** (с температурой) и **RAM** с круговыми индикаторами + нижние пилюли **Диска** и **GPU** (опционально **Сеть** и **Swap**)
- Тональная палитра Material 3 Expressive из 8 цветов с автоподстройкой под светлую/тёмную тему KDE
- Текстовый конфиг `~/.config/m3-expressive-taskmanager/config.toml` с живой перезагрузкой при сохранении

## Конфигурация (`config.toml`)
```toml
color = "Violet"      # Rose, Tangerine, Amber, Matcha, Teal, Cobalt, Violet, Berry или 0.0..1.0
metrics = ["cpu", "ram", "disk_space", "gpu"] # + "net", "swap"
gpu_device = "all"    # "all", "gpu0", "gpu1", ...
disk_device = "all"   # "all" или ID сенсора
show_cpu_temp = true
```

## Установка
```bash
./install.sh
```

После этого добавь **M3 Expressive Task Manager** на рабочий стол или панель KDE Plasma 6 (или открой в отдельном окне командой `plasmawindowed m3expressivetaskmanager`).

## Лицензия
GNU General Public License v3.0 or later — см. [LICENSE](LICENSE).
