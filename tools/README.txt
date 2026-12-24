Body Hero - 웹캠 동작 인식
==========================

게임이 알아서 켜고 끕니다. 문제를 찾을 때만 아래처럼 직접 켜 보세요.

  run_python.bat webcam_bridge.py --preview --debug   카메라 화면과 인식 결과 보기 (Q로 종료)
  run_python.bat list_cameras.py                      연결된 카메라 번호 보기

파일
  webcam_bridge.py      카메라 -> 자세 -> 동작 판정 -> 게임에 전송
  player_tracker.py     여러 사람 중 누가 플레이어인지 고르기
  action_decider.py     확률을 동작 한 번으로 바꾸는 규칙, 민감도 세 단계
  game_link.py          게임과 주고받는 UDP
  pose_model.py/.npz    동작 분류 모델
  pose_landmarker.task  MediaPipe 자세 모델 (Google)
  python_embed/         파이썬 (처음 켤 때 자동으로 받음)

파이썬 꾸러미 다시 만들기: build_python_embed.bat
배포 폴더에 넣기: powershell -File package_release.ps1 -ExportDir "내보낸 폴더"
