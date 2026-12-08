#!/usr/bin/env bash
# dms-wallpaper-guard.sh — 启动 DMS 前清掉指向已消失文件的壁纸路径。
#
# 背景：`dms ipc call wallpaper set /tmp/xxx.png` 会把路径持久化进
# ~/.config/dms/profiles/<id>/profile.json 的 session.wallpaperPath。
# /tmp 被清理后，DMS 每次启动都拿这个不存在的文件去跑 matugen 取源色，
# 报 "Could not get source color from image"，整套动态配色停在旧值。
#
# 本机壁纸由 we-layerd（Wallpaper Engine）渲染，DMS 只负责取色，
# 所以这些路径失效时清空即可，不影响壁纸显示。
#
# 用法：dms-wallpaper-guard.sh    （无参数，始终退出 0）

set -uo pipefail

DMS_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/dms"
DMS_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dms"
DMS_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/dms"

CHANGED=0

# 找出 JSON 里所有「绝对路径型壁纸字段」的值，输出 JSON 数组。
# 只认 string、以 / 开头、键名含 wallpaper（大小写不敏感）。
collect_paths() {
    jq -c '
        [ paths(scalars) as $p
          | getpath($p) as $v
          | select(($v | type) == "string")
          | select($v | test("^/"))
          | select(($p | join(".")) | test("wallpaper"; "i"))
          | $v ]
        | unique
    ' "$1" 2>/dev/null || echo '[]'
}

# 把落在失效集合里的壁纸字段清空；$1=文件 $2=失效路径 JSON 数组
clear_paths() {
    local file="$1" bad="$2"
    [[ "$bad" == "[]" ]] && return 0

    local tmp
    tmp="$(mktemp "${file}.XXXXXX")" || return 0
    if jq --argjson bad "$bad" '
            walk(
                if type == "object" then
                    with_entries(
                        .value as $v
                        | if ($v | type) == "string" and ($bad | index($v))
                          then .value = "" else . end)
                else . end)
        ' "$file" > "$tmp" 2>/dev/null && [[ -s "$tmp" ]]; then
        chmod --reference="$file" "$tmp" 2>/dev/null || chmod 644 "$tmp"
        mv -f "$tmp" "$file"
        printf '  清空 %s 里的 %s\n' "${file#"$HOME"/}" "$bad"
        CHANGED=1
    else
        rm -f "$tmp"
    fi
}

# 给定 JSON 里所有路径值，筛出磁盘上不存在的那些，输出 JSON 数组。
missing_of() {
    local paths bad="[]" p
    paths="$(collect_paths "$1")"
    [[ "$paths" == "[]" || -z "$paths" ]] && { echo '[]'; return 0; }

    while IFS= read -r p; do
        [[ -n "$p" && ! -e "$p" ]] || continue
        bad="$(jq -c --arg p "$p" '. + [$p] | unique' <<<"$bad")"
    done < <(jq -r '.[]' <<<"$paths")

    echo "$bad"
}

# ---- 1. 活动 profile ----
PROFILE=""
if [[ -f "$DMS_STATE/session.json" ]]; then
    ACTIVE="$(jq -r '.activeConfigProfile // ""' "$DMS_STATE/session.json" 2>/dev/null)"
    [[ -n "$ACTIVE" && -f "$DMS_CONFIG/profiles/$ACTIVE/profile.json" ]] \
        && PROFILE="$DMS_CONFIG/profiles/$ACTIVE/profile.json"
fi
if [[ -z "$PROFILE" ]]; then
    for candidate in "$DMS_CONFIG"/profiles/*/profile.json; do
        [[ -f "$candidate" ]] && PROFILE="$candidate" && break
    done
fi

if [[ -n "$PROFILE" ]]; then
    BAD="$(missing_of "$PROFILE")"
    clear_paths "$PROFILE" "$BAD"
fi

# ---- 2. 运行时 session 快照 ----
if [[ -f "$DMS_STATE/session.json" ]]; then
    BAD="$(missing_of "$DMS_STATE/session.json")"
    clear_paths "$DMS_STATE/session.json" "$BAD"
fi

# ---- 3. 预览缓存里引用失效文件的 key ----
if [[ -f "$DMS_CACHE/cache.json" ]]; then
    BAD_KEY="$(jq -r '.matugenPreviews.key // ""' "$DMS_CACHE/cache.json" 2>/dev/null)"
    if [[ -n "$BAD_KEY" ]]; then
        # key 形如 <seed>|<contrast>|<image 或空>|<spec>
        IMG="$(cut -d'|' -f3 <<<"$BAD_KEY")"
        if [[ -n "$IMG" && "$IMG" == /* && ! -e "$IMG" ]]; then
            tmp="$(mktemp "$DMS_CACHE/cache.json.XXXXXX")" || tmp=""
            if [[ -n "$tmp" ]] && jq 'del(.matugenPreviews)' "$DMS_CACHE/cache.json" > "$tmp" 2>/dev/null && [[ -s "$tmp" ]]; then
                chmod --reference="$DMS_CACHE/cache.json" "$tmp" 2>/dev/null || chmod 644 "$tmp"
                mv -f "$tmp" "$DMS_CACHE/cache.json"
                printf '  丢弃失效预览缓存（%s）\n' "$IMG"
                CHANGED=1
            else
                rm -f "${tmp:-}"
            fi
        fi
    fi
fi

(( CHANGED )) && printf 'dms-wallpaper-guard: 已清理失效壁纸路径\n'
exit 0
