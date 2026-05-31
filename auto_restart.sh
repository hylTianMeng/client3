#!/bin/bash
# 自动监控训练脚本 — 进程崩了自动重启，从最新 checkpoint 继续

PYTHON="/home/ubuntu/client/.venv/bin/python"
TRAIN_SCRIPT="/home/ubuntu/client/model_train.py"
DEFAULT_ARGS="--player1-init random --player2-init random --player1-policy puct --player2-policy puct --disable-eval --epochs 100 --batch-size 4096 --games-per-iter 4 --num-workers 4 --buffer-size 1500 --iterations 80"

export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True

cd /home/ubuntu/client || exit 1

restart_count=0
run_dir=""

while true; do
    # 找到最新的 model
    LATEST_MODEL=$(find training_data_2 -name "latest_model.pt" -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | awk '{print $2}')
    LATEST_ITER=$(find training_data_2 -name "iteration_*_model.pt" -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | awk '{print $2}')
    
    if [ -z "$LATEST_MODEL" ]; then
        echo "[$(date)] 找不到模型文件，使用初始模型"
        RESUME_ARG=""
        LOAD_ARG=""
    else
        MODEL_DIR=$(dirname "$LATEST_MODEL")
        echo "[$(date)] 从 $LATEST_MODEL 恢复训练 (restart=$restart_count)"
        RESUME_ARG="--resume-model $LATEST_MODEL"
        LOAD_ARG="--load-folder $MODEL_DIR"
    fi

    echo "[$(date)] 启动训练..."
    
    $PYTHON $TRAIN_SCRIPT \
        $RESUME_ARG \
        $DEFAULT_ARGS \
        $LOAD_ARG 2>&1

    EXIT_CODE=$?
    restart_count=$((restart_count + 1))
    
    echo "[$(date)] 训练进程退出 (code=$EXIT_CODE)，10秒后重启..."
    sleep 10
    
    # 清理可能的僵尸进程
    pkill -f "model_train.py" 2>/dev/null
    pkill -f "multiprocessing.spawn" 2>/dev/null
    sleep 5
done
