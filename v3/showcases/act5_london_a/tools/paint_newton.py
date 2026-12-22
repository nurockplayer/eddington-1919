"""Paint an original late-seventeenth-century Newton study from layered paths."""
import math
import random
import subprocess


def paint(directory):
    rng = random.Random(1704)
    svg = directory / "oil-study.svg"
    png = directory / "Newton-oil-study.jpg"
    parts = ["""<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="2048" viewBox="0 0 800 990" preserveAspectRatio="none">
    <defs>
      <radialGradient id="dark" cx=".36" cy=".31" r=".77"><stop stop-color="#665344"/><stop offset=".5" stop-color="#302923"/><stop offset="1" stop-color="#121618"/></radialGradient>
      <linearGradient id="cloth" x1=".16" y1=".1" x2=".92" y2=".85"><stop stop-color="#62594b"/><stop offset=".38" stop-color="#373837"/><stop offset=".74" stop-color="#1c2427"/><stop offset="1" stop-color="#322720"/></linearGradient>
      <linearGradient id="skin" x1="0" y1=".32" x2="1" y2=".56"><stop stop-color="#d9ad82"/><stop offset=".41" stop-color="#ba8764"/><stop offset=".71" stop-color="#956447"/><stop offset="1" stop-color="#613e31"/></linearGradient>
      <radialGradient id="cheek" cx=".36" cy=".27" r=".72"><stop stop-color="#e0b38c"/><stop offset=".66" stop-color="#bd8967"/><stop offset="1" stop-color="#a46a50" stop-opacity=".12"/></radialGradient>
      <linearGradient id="hair" x1=".12" y1=".16" x2=".98" y2=".86"><stop stop-color="#9d8770"/><stop offset=".31" stop-color="#716151"/><stop offset=".75" stop-color="#41372e"/><stop offset="1" stop-color="#292623"/></linearGradient>
      <linearGradient id="linen" x1=".08" y1=".1" x2=".9" y2=".82"><stop stop-color="#e3d5b4"/><stop offset=".52" stop-color="#aea08a"/><stop offset="1" stop-color="#70695f"/></linearGradient>
      <clipPath id="wig"><path d="M194 739Q143 658 211 513Q218 457 201 400Q199 272 259 202Q333 121 428 147Q503 125 567 219Q607 265 593 384Q650 504 631 581Q696 672 630 767Q498 836 465 658L309 635Q271 759 194 739ZM311 299Q287 387 313 506Q344 593 433 589Q507 544 529 446L515 326Q479 245 392 250Z" fill-rule="evenodd"/></clipPath>
    </defs>
    <rect width="800" height="990" fill="url(#dark)"/>
    <path fill="#584333" opacity=".21" d="M0 0H251L121 379L178 651L0 889Z"/>
    <path fill="#78a09f" opacity=".08" d="M585 0H800V870Q680 697 655 391Z"/>
    <path fill="url(#cloth)" d="M40 990Q53 838 116 774Q178 720 250 682L325 602L462 591Q513 654 609 695Q719 717 755 820L800 990Z"/>
    <path fill="#79715a" opacity=".61" d="M47 990Q84 809 224 729L307 674Q268 752 160 847L118 990Z"/>
    <path fill="#aaa286" opacity=".26" d="M81 962Q107 847 255 760Q186 836 144 963Z"/>
    <path fill="#161e22" opacity=".68" d="M298 706Q268 820 315 990H507Q400 922 394 742Z"/>
    <path fill="#7c6a53" opacity=".39" d="M467 700Q513 740 612 808Q671 879 673 990H718Q726 882 653 810Q569 762 525 684Z"/>
    <path fill="#110f10" opacity=".54" d="M696 801Q735 844 794 981L767 952Q739 888 696 801Z"/>
    <path fill="url(#skin)" d="M348 504Q354 591 317 628L363 718L461 696L490 606Q454 583 459 512Z"/>
    <path fill="#a47757" d="M366 529Q375 595 354 631L412 665L439 611L439 558Z"/>
    <path fill="url(#linen)" d="M315 622L354 607L403 661L452 608L481 620L497 707L472 728L474 785L418 847L367 798L370 755L336 720Z"/>
    <path fill="#f0dfba" opacity=".67" d="M352 615Q372 645 409 671L373 738Q347 723 335 689Z"/>
    <path fill="#f0dfba" opacity=".57" d="M438 641L461 619L480 680L455 727L413 674Z"/>
    <path fill="#6d665b" opacity=".76" d="M402 680L383 748L416 727L394 803L431 765L422 833L464 780L456 735L474 696L437 724L450 676L416 717Z"/>
    <path fill="url(#hair)" d="M194 739Q143 658 211 513Q218 457 201 400Q199 272 259 202Q333 121 428 147Q503 125 567 219Q607 265 593 384Q650 504 631 581Q696 672 630 767Q498 836 465 658L309 635Q271 759 194 739Z"/>
    <path fill="url(#skin)" d="M304 302Q325 249 398 250Q470 250 511 306Q532 353 522 404L511 464Q504 517 473 552Q451 577 408 583Q370 577 336 547Q316 525 307 490L293 403Q287 354 304 302Z"/>
    <path fill="url(#cheek)" d="M303 310Q319 278 365 276Q409 273 443 305L444 354Q400 363 377 399Q370 423 384 453Q372 527 331 504Q305 481 299 421Q290 365 303 310Z"/>
    <path fill="#dfae84" opacity=".47" d="M314 316Q342 295 394 303L425 318Q366 323 333 342L308 366Z"/>
    <path fill="#7b493c" opacity=".7" d="M451 339Q496 344 514 376L503 424L478 415L466 388L439 374Z"/>
    <path fill="#7f4f41" opacity=".63" d="M311 401Q343 361 390 381L393 411Q360 402 333 431L310 438Z"/>
    <path fill="#6a4435" opacity=".72" d="M487 423Q500 438 502 471Q483 531 459 547L421 566Q466 522 444 493L458 469Z"/>
    <path fill="#a86d54" opacity=".67" d="M320 452Q344 437 376 432Q363 476 344 497L330 496Z"/>
    <path fill="#c48e6a" d="M395 390Q410 377 421 393Q424 419 441 441L435 460Q413 473 389 461L383 450Q393 434 395 390Z"/>
    <path fill="#edbd8e" opacity=".71" d="M402 394Q413 405 418 432L427 448Q414 450 403 439L395 449Q401 427 402 394Z"/>
    <path fill="#694337" d="M386 451Q392 445 401 451L398 456L386 456ZM421 450Q431 444 438 450L434 457L423 459Z"/>
    <path fill="none" stroke="#544035" stroke-width="6" stroke-linecap="round" d="M320 378Q353 360 382 369M447 369Q475 365 495 382"/>
    <path fill="#c8aa92" d="M322 397Q344 379 370 390L380 398Q348 411 322 397ZM447 395Q469 381 490 397Q473 409 450 405Z"/>
    <path fill="#675d46" d="M347 387Q364 386 367 397Q362 409 349 405Q340 397 347 387ZM464 389Q480 387 481 398Q475 409 464 403Q459 398 464 389Z"/>
    <path fill="#272625" d="M355 390a6 6 0 1 0 1 0Zm117 1a5.5 5.5 0 1 0 1 0Z"/>
    <path fill="#e3c8a9" d="M356 390a2.3 2.3 0 1 0 1 0Zm117 1a2 2 0 1 0 1 0Z"/>
    <path fill="none" stroke="#644137" stroke-width="3.6" d="M320 398Q348 379 379 396M446 397Q467 381 492 397"/>
    <path fill="#9b5f50" d="M377 490Q390 482 404 481L416 484L429 480L450 487Q436 503 414 505Q392 504 377 490Z"/>
    <path fill="none" stroke="#6b4439" stroke-width="3.1" stroke-linecap="round" d="M377 491Q390 489 404 492Q432 493 448 486"/>
    <path fill="#d6a17e" opacity=".63" d="M391 505Q410 513 437 505L432 519Q410 529 394 520Z"/>
    <path fill="#dba881" opacity=".59" d="M379 528Q405 531 430 527L445 537Q423 551 397 547Z"/>
    <path fill="#734a37" opacity=".49" d="M355 469Q365 470 371 478L366 503Q364 486 355 469ZM448 464Q461 470 466 490L457 483Z"/>
    <path fill="none" stroke="#e3b389" stroke-opacity=".38" stroke-width="2" d="M327 342Q364 334 389 341M329 351Q357 344 373 348M332 422Q348 429 365 421M453 415Q470 420 485 411"/>
    <g clip-path="url(#wig)">"""]
    # Tangled locks share a directional shading gradient and split into fine bristles.
    for band in range(4):
        for i in range(26):
            t = i/25 * math.tau
            cx = 415 + (176+band*10)*math.cos(t)
            cy = 434 + (262+band*14)*math.sin(t)
            phase = rng.uniform(0, math.tau)
            length = rng.uniform(45, 103)
            amplitude = rng.uniform(13, 37)
            for stroke in range(5):
                coords = [(cx + (stroke-2)*2.9 + amplitude*math.sin(phase+v*math.tau*.98),
                           cy + length*v + 7*math.cos(phase+v*math.tau))
                          for v in (j/23 for j in range(24))]
                line = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in coords)
                color = ["#30241e", "#b29a7e", "#8d7660", "#b7a28a", "#534439"][stroke]
                opacity = [.48,.33,.34,.25,.47][stroke] * (1 if cx < 425 else .62)
                parts.append(f'<path d="{line}" fill="none" stroke="{color}" stroke-width="{6 if stroke==0 else 2.4}" stroke-opacity="{opacity:.2f}" stroke-linecap="round"/>')
    parts.append("</g>")
    for i in range(13500):
        x, y = rng.uniform(0,800), rng.uniform(0,990)
        dx, dy = rng.uniform(.4,3.2), rng.uniform(-1.8,1.8)
        color = "#e4bd8d" if i%2 else "#14161a"
        parts.append(f'<path d="M{x:.1f} {y:.1f}l{dx:.1f} {dy:.1f}" stroke="{color}" stroke-opacity="{rng.uniform(.035,.13):.2f}" stroke-width="{rng.uniform(.5,1.5):.1f}"/>')
    parts.append("</svg>")
    svg.write_text("".join(parts))
    subprocess.run(["magick", "-limit", "thread", "2", str(svg), "-quality", "92", str(png)], check=True)
    return png
