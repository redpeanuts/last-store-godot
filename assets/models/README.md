# 찰흙 3D 모델(.glb) 넣는 방법

이 프로젝트는 아래 경로에 `.glb` 파일을 넣으면 임시 캡슐을 **자동으로 실제 찰흙 3D 모델로 교체**합니다 (`scripts/player_controller.gd`, `scripts/zombie.gd`).

| 넣을 파일 경로 | 사용할 기존 참고 그림 | 작업 순서 |
| --- | --- | --- |
| `assets/models/survivor.glb` | `mini-apps/last-store/assets/surv_s.png`, `surv_n.png` (또는 `downloads/sprite_survivor_raw.png`) | Tripo3D / Meshy에서 Image-to-3D → `.fbx`/`.glb` 내보내기 → Mixamo에서 `idle`, `walk`, `attack` 애니메이션 리깅 → `.glb` 저장 |
| `assets/models/zombie.glb` | `mini-apps/last-store/assets/zombie.png` | Tripo3D / Meshy에서 Image-to-3D → Mixamo 리깅 → `.glb` 저장 |
| `assets/models/store.glb` | `attachments/2026-12-25/dark-zombie-day.png` | (선택) 편의점 외관 찰흙 건물 교체용 |

## 참고
- 모든 모델에는 `shaders/clay_matte.gdshader` 매트 찰흙 셰이더(지문 미세 범프 + 림라이트)가 자동으로 입혀집니다.
- `GitHub`에 이 폴더를 올리면 `.github/workflows/build-android.yml`이 자동으로 안드로이드 **`last-store-debug.apk`**를 빌드합니다.
