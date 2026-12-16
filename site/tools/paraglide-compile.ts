// 타입 검사처럼 vite를 거치지 않는 명령 앞에서 번역 코드를 만든다
import { compile } from '@inlang/paraglide-js';
import { paraglideOptions } from '../src/lib/paraglide-options.ts';

await compile(paraglideOptions);
