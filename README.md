# PowerMode (MMIOShift + PowerModeMenu)

Инструмент для снятия программных и тепловых ограничений производительности на Intel MacBook Pro (протестировано на **MacBookPro16,3**, `Intel Core i5-8257U`, macOS Ventura 13.7.8) с удобным переключателем режимов в меню-баре.

## Зачем это нужно
На некоторых Intel Mac под macOS частота процессора под нагрузкой зажимается до базовых `1.4 ГГц` из-за совокупности ограничений:
- **MMIO `0xFED159A0`** (`MCHBAR PACKAGE_POWER_LIMIT`), где прошивка/SMC держит лимит ~15 Вт даже при открытом MSR `0x610`;
- **BD PROCHOT** (`MSR 0x1FC`);
- **HWP (`IA32_HWP_REQUEST`, `MSR 0x774`)** и системного демона **`thermald`**.

**PowerMode** объединяет собственный драйвер ядра `MMIOShift.kext`, `VoltageShift`, управление `thermald`, `pmset`, `Macs Fan Control` и меню-бар приложение `PowerModeMenu.app`.

---

## Режимы работы

| Режим | PL1 / PL2 (MMIO) | Turbo / BD PROCHOT | HWP Min / EPP | `thermald` | `lowpowermode` | Macs Fan Control |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Эко / Батарея** | `10W / 15W` | Off / On | `400 МГц` / `200` | Вкл | `1` | `Auto` |
| **Сток** | `15W / 25W` | On / On | `400 МГц` / `144` | Вкл | `0` | `Auto` |
| **Баланс** | `25W / 35W` | On / Off | `400 МГц` / `64` | Выкл | `0` | `52°C – 82°C` |
| **Максимум** | `35W / 45W` | On / Off | `2.0 ГГц` / `0` | Выкл | `0` | `45°C – 75°C` |
| **Ультра** | `45W / 60W` | On / Off | `3.7 ГГц` / `0` | Выкл | `0` | `35°C – 65°C` |

### Дополнительные возможности в режимах «Максимум» и «Ультра»
- **Авто-восстановление**: при выходе из сна и каждые 15 секунд настройки тихо переприменяются (`keepalive`).
- **Отключение App Nap** (`NSAppSleepDisabled = YES`).
- **Ускорение UI (в «Ультра»)**: отключение анимаций окон и Dock, отключение прозрачности (`reduceTransparency = true`) для разгрузки Intel Iris Plus 645, приоритезация активного окна (`taskpolicy -B`).
- **Умный прогрев кэша (RAM Pre-warming)**: запоминание частых программ в `~/Library/Application Support/PowerModeMenu/frequent_apps.json` и фоновый прогрев их бинарников при старте и пробуждении, плюс тумблер **«Держать частые программы в памяти»**.

---

## Требования
1. **Отключённый SIP** (`csrutil disable` из Recovery Mode `Cmd + R`) — необходимо для загрузки сторонних `.kext` (`MMIOShift.kext` и `VoltageShift.kext`) и управления `thermald`.
2. Установленный [VoltageShift](https://github.com/sicreative/VoltageShift) в `~/Downloads/VoltageShift/`.
3. *(Опционально)* **Macs Fan Control** в `/Applications/Macs Fan Control.app`.

---

## Установка из релиза (Beta 1.0)

1. Скачайте и распакуйте `PowerMode-beta-1.0.zip` в `~/Downloads/MMIOShift`.
2. Выставьте права на драйвер ядра и загрузите его:
   ```bash
   sudo chown -R root:wheel ~/Downloads/MMIOShift/MMIOShift.kext
   sudo kmutil load -p ~/Downloads/MMIOShift/MMIOShift.kext
   ```
   *(При первом запуске разрешите расширение в «Системные настройки → Конфиденциальность и безопасность» и перезагрузитесь.)*
3. Скопируйте приложение в `/Applications`:
   ```bash
   cp -R ~/Downloads/MMIOShift/PowerModeMenu.app /Applications/
   ```
4. Разрешите переключение режимов из трея без запроса пароля:
   ```bash
   echo "$USER ALL=(ALL) NOPASSWD: /Users/$USER/Downloads/MMIOShift/apply_mode.sh" | sudo tee /etc/sudoers.d/mmioshift
   sudo chmod 440 /etc/sudoers.d/mmioshift
   ```
5. *(Опционально)* Добавьте автоприменение режима `max` при старте macOS (убедитесь, что путь к `apply_mode.sh` внутри `com.local.mmioshift.boot.plist` соответствует месту установки, по умолчанию `/usr/local/libexec/mmioshift/apply_mode.sh`):
   ```bash
   sudo cp ~/Downloads/MMIOShift/com.local.mmioshift.boot.plist /Library/LaunchDaemons/
   sudo chown root:wheel /Library/LaunchDaemons/com.local.mmioshift.boot.plist
   sudo launchctl bootstrap system /Library/LaunchDaemons/com.local.mmioshift.boot.plist
   ```

---

## Сборка из исходников
Требуется установленный Xcode или Xcode Command Line Tools (`Kernel.framework/Headers`):
```bash
./build.sh
swiftc -O -framework Cocoa PowerModeMenu.swift -o PowerModeMenu.app/Contents/MacOS/PowerModeMenu
codesign --force --sign - PowerModeMenu.app
```

---

## Структура проекта
- `MMIOShiftKext.cpp` — драйвер ядра (`IOService` / `IOUserClient`) для безопасного чтения/записи MMIO в диапазоне MCHBAR (`0xFED10000–0xFED17FFF`).
- `mmioshift.mm` — CLI-утилита (`plinfo`, `setpl`, `read`, `write`).
- `MMIOShiftShared.h` — общая структура запросов user-space ↔ kernel-space.
- `apply_mode.sh` — скрипт применения профилей питания, MSR/MMIO, `thermald` и UI-твиков.
- `PowerModeMenu.swift` — меню-бар приложение на AppKit с SF Symbols и авто-прогревом кэша.
- `build.sh` — скрипт сборки `.kext` и CLI.

> [!CAUTION]
> Работа с MMIO и отключение `thermald` снимают штатные ограничения Apple. Используйте совместно с адекватным охлаждением (например, термоинтерфейс PTM7950 + настроенная кривая в Macs Fan Control).
