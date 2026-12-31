#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""GPU 脚本的兼容层：有 cupy 用 cupy（4090），没有就回退到 numpy（任何机器都能跑）。

用法（所有 `*_gpu.py` 已按此改写）：

    from _gpu_compat import cp, BACKEND, out_path
    print("backend:", BACKEND)

为什么不能直接 `import numpy as cp`：
  1. 脚本里大量写 `(V < lo).sum().get()` —— numpy 标量没有 `.get()`，也不能给
     numpy 的不可变类型打补丁；这里用 ndarray 子类 `_Np` + 标量包装 `_S` 解决
     （归约/索引返回 `_S`，它带 `.get()`，也支持 float()/int()/比较/四则运算）。
  2. 脚本里调 `cp.get_default_memory_pool().free_all_blocks()` —— numpy 没这东西，
     这里给一个空实现的 `_Pool`。
  3. `cp.random` 与 `np.random` 的随机流不同：**含随机数的脚本，numpy 回退与 GPU
     结果不逐位相同，只保证结论一致**（文档里如实写明，不能写「完全一致」）。

环境变量 `LABGUARD_FORCE_NUMPY=1` 可强制走 numpy（用来做「GPU vs numpy 回退」对比）。
"""
import os
import sys

import numpy as np

_FORCE_NUMPY = os.environ.get("LABGUARD_FORCE_NUMPY", "") not in ("", "0", "false", "False")

if _FORCE_NUMPY:
    _cp = None
else:
    try:
        import cupy as _cp  # type: ignore
    except Exception:  # 没装 cupy / 没 CUDA 头文件 / 没显卡
        _cp = None

BACKEND = "cupy" if _cp is not None else "numpy"


class _S:
    """标量包装：带 `.get()`，并支持 float()/int()/bool()/比较/四则运算。"""

    __slots__ = ("v",)

    def __init__(self, v):
        self.v = v

    def get(self):
        return self.v

    def __float__(self):
        return float(self.v)

    def __int__(self):
        return int(self.v)

    def __index__(self):
        return int(self.v)

    def __bool__(self):
        return bool(self.v)

    def __repr__(self):
        return "_S(%r)" % (self.v,)

    def sum(self, *a, **k):
        return _S(np.asarray(self.v).sum(*a, **k))

    def mean(self, *a, **k):
        return _S(np.asarray(self.v).mean(*a, **k))

    def astype(self, *a, **k):
        return _S(np.asarray(self.v).astype(*a, **k))

    @property
    def shape(self):
        return np.asarray(self.v).shape

    @property
    def T(self):
        return _S(np.asarray(self.v).T)

    def __array__(self, dtype=None):
        # 让 numpy ufunc（sqrt/exp/log…）接受 _S 作为输入
        return np.asarray(self.v, dtype=dtype)

    def __array_ufunc__(self, ufunc, method, *inputs, **kwargs):
        args = [x.v if isinstance(x, _S) else x for x in inputs]
        r = getattr(ufunc, method)(*args, **kwargs)
        if isinstance(r, np.ndarray):
            return _wrap(r)
        if isinstance(r, np.generic):
            return _S(r.item())
        return r

    @staticmethod
    def _u(x):
        return x.v if isinstance(x, _S) else x

    def __add__(self, o):
        return _S(self.v + self._u(o))

    def __radd__(self, o):
        return _S(o + self.v)

    def __sub__(self, o):
        return _S(self.v - self._u(o))

    def __rsub__(self, o):
        return _S(o - self.v)

    def __mul__(self, o):
        return _S(self.v * self._u(o))

    def __rmul__(self, o):
        return _S(o * self.v)

    def __truediv__(self, o):
        return _S(self.v / self._u(o))

    def __rtruediv__(self, o):
        return _S(o / self.v)

    def __pow__(self, o):
        return _S(self.v ** self._u(o))

    def __neg__(self):
        return _S(-self.v)

    def __lt__(self, o):
        return bool(self.v < self._u(o))

    def __le__(self, o):
        return bool(self.v <= self._u(o))

    def __gt__(self, o):
        return bool(self.v > self._u(o))

    def __ge__(self, o):
        return bool(self.v >= self._u(o))

    def __eq__(self, o):
        return bool(self.v == self._u(o))

    def __hash__(self):
        return hash(self.v)


def _wrap(x):
    """numpy 结果 → 带 .get() 的包装（0 维 → _S，其它 → _Np）。"""
    if isinstance(x, _S):
        return x
    a = np.asarray(x)
    if a.ndim == 0:
        return _S(a.item())
    return a.view(_Np)


class _Np(np.ndarray):
    """ndarray 子类：`.get()` + 归约返回 _S/_Np（都带 .get()）。"""

    def get(self):
        a = np.asarray(self)
        return a.item() if a.ndim == 0 else a

    def __getitem__(self, key):
        r = self.view(np.ndarray).__getitem__(key)
        if np.ndim(r) == 0 and not isinstance(r, np.ndarray):
            return _S(r)
        return _wrap(r)

    def _red(self, fn, *a, **k):
        r = fn(self.view(np.ndarray), *a, **k)
        if np.ndim(r) == 0:
            return _S(r)
        return _wrap(r)

    def sum(self, *a, **k):
        return self._red(np.ndarray.sum, *a, **k)

    def mean(self, *a, **k):
        return self._red(np.ndarray.mean, *a, **k)

    def max(self, *a, **k):
        return self._red(np.ndarray.max, *a, **k)

    def min(self, *a, **k):
        return self._red(np.ndarray.min, *a, **k)

    def std(self, *a, **k):
        return self._red(np.ndarray.std, *a, **k)

    def var(self, *a, **k):
        return self._red(np.ndarray.var, *a, **k)

    def argmax(self, *a, **k):
        return self._red(np.ndarray.argmax, *a, **k)

    def argmin(self, *a, **k):
        return self._red(np.ndarray.argmin, *a, **k)

    def prod(self, *a, **k):
        return self._red(np.ndarray.prod, *a, **k)

    def __matmul__(self, other):
        return _wrap(np.asarray(self) @ (other.v if isinstance(other, _S) else np.asarray(other)))

    def __rmatmul__(self, other):
        return _wrap(np.asarray(other) @ np.asarray(self))


class _Pool:
    def free_all_blocks(self):
        pass


class _NpRandom:
    """numpy.random 的薄包装：接受 cupy 风格的 `dtype=` 参数（绘图/随机数用）。

    注意：numpy 的 random.normal/randint/random **不接受 dtype**（cupy 接受），
    所以直接 `np.random.normal(0,1,size=(b,k),dtype=np.float32)` 会 TypeError。
    """

    def __init__(self):
        self._r = np.random
        self._gen = np.random.default_rng()

    def _dtype(self, k, default=np.float64):
        d = k.pop("dtype", None)
        return np.dtype(d) if d is not None else np.dtype(default)

    def normal(self, *a, **k):
        dt = self._dtype(k)
        return _wrap(self._gen.normal(*a, **k).astype(dt, copy=False))

    def randint(self, *a, **k):
        dt = self._dtype(k, np.int64)
        return _wrap(self._gen.integers(*a, **k).astype(dt, copy=False))

    def random(self, *a, **k):
        dt = self._dtype(k)
        return _wrap(self._gen.random(*a, **k).astype(dt, copy=False))

    def permutation(self, *a, **k):
        return _wrap(self._gen.permutation(*a, **k))

    def seed(self, s=None):
        """对齐 `cp.random.seed(s)`：重新建一个 Generator（numpy 的 Generator 不能就地 reseed）。"""
        self._gen = np.random.default_rng(s)

    def __getattr__(self, name):
        return getattr(self._gen, name)


class _NumpyShim:
    """把脚本用到的 cp.* 映射到 numpy（结果包装成 _Np/_S）。"""

    def __init__(self):
        # 这些 numpy 函数返回 ndarray / 标量 → 统一包成 _Np / _S（带 .get()）
        for name in (
            "arange", "zeros", "ones", "empty", "linspace", "stack", "concatenate",
            "where", "abs", "log", "log1p", "log10", "exp", "sqrt", "power", "sign",
            "maximum", "minimum", "median", "mean", "sum", "sort", "argsort", "percentile",
            "argmax", "argmin", "std", "var", "prod",
            "clip", "cumsum", "isnan", "isfinite",
            # perm_pvalue_gpu.py 用到的无放回抽样（cupy 有，numpy 也有同名函数）
            "argpartition", "partition", "take_along_axis", "put_along_axis",
            "unique", "bincount", "dot", "transpose", "reshape", "ravel", "repeat", "tile",
        ):
            fn = getattr(np, name, None)
            if fn is not None:
                setattr(self, name, self._wraps(fn))
        for name in ("float32", "float64", "int32", "int64", "float", "int", "intp"):
            setattr(self, name, getattr(np, name, None))
        self.random = _NpRandom()

    @staticmethod
    def _wraps(fn):
        def _f(*a, **k):
            args = [x.v if isinstance(x, _S) else x for x in a]
            kw = {kk: (vv.v if isinstance(vv, _S) else vv) for kk, vv in k.items()}
            r = fn(*args, **kw)
            if isinstance(r, np.ndarray):
                return _wrap(r)
            if isinstance(r, np.generic):
                return _S(r.item())
            return r
        _f.__name__ = getattr(fn, "__name__", "f")
        return _f

    def asarray(self, x, *a, **k):
        return _wrap(np.asarray(x, *a, **k))

    def asnumpy(self, x):
        return np.asarray(x)

    def get_default_memory_pool(self):
        return _Pool()


cp = _cp if _cp is not None else _NumpyShim()


def out_path(default, argv_index=None):
    """输出路径：`LABGUARD_OUT` 环境变量优先，其次命令行参数（仅当显式给出 argv_index），
    最后用默认值。

    目的：**跑验证时绝不要覆盖 docs/ 里已发布的证据文件**。
    例：`LABGUARD_OUT=/tmp/tg.json python scripts/threshold_grid_gpu.py`

    注意：`cps_calibrate_gpu.py` / `trend_calibrate_gpu.py` 的第 1 个位置参数是模拟次数 N，
    所以它们必须用 `out_path(..., 2)`（或只用环境变量），否则 N 会被当成输出路径。
    """
    env = os.environ.get("LABGUARD_OUT", "").strip()
    if env:
        return env
    if argv_index is not None and len(sys.argv) > argv_index:
        return sys.argv[argv_index]
    return default
