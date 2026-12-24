"""공통 경로. 중간 산출물은 BH_WORK(기본: 이 폴더의 _work, git 제외)에 둔다."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
WORK = os.environ.get("BH_WORK", os.path.join(HERE, "_work"))
os.makedirs(WORK, exist_ok=True)
CV_SPLIT = os.path.join(REPO, "experiments", "extra_v15", "results_groupcv", "groupcv_split.json")
GAME_MODEL = os.path.join(REPO, "experiments", "v11_model", "pose_classifier_seq_len4.keras")
CANDIDATE = os.path.join(HERE, "pose_classifier_seq_len4_v12_candidate.keras")
w = lambda *p: os.path.join(WORK, *p)
h = lambda *p: os.path.join(HERE, *p)
