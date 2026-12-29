Body Hero 웹캠 동작 인식

게임이 알아서 켜고 끕니다. 잘 안 될 때만 직접 켜서 확인하세요.

  run_python.bat webcam_bridge.py --preview --debug   인식하는 영상과 결과 보기 (Q로 끝내기)
  run_python.bat list_cameras.py                      연결된 카메라 번호 보기

파일
  webcam_bridge.py      카메라 -> 자세 -> 동작 판정 -> 게임으로 보내기
  player_tracker.py     화면 속 여러 사람 중 플레이어 고르기
  action_decider.py     모델의 확률을 동작 한 번으로 바꾸기, 민감도 세 단계
  arm_motion.py         손의 움직임과 주먹의 빠르기 재기
  game_link.py          게임과 주고받기 (UDP)
  pose_model.py, .npz   동작 분류 모델
  pose_landmarker.task  자세 모델 (MediaPipe, Google)
  python_embed/         파이썬. 없으면 처음 켤 때 자동으로 받습니다
