"""Shared Workstation installation plan and Ubuntu setup menu."""
import argparse
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys


HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
GROUPS = (("languages", "Languages"), ("components", "Tools"))
MENU_MARGIN = 8
MENU_WIDTH = 64


def load_catalog():
    return json.loads((HERE / "setup-options.json").read_text(encoding="utf-8"))


def split_selection(catalog, choices):
    languages = [option["id"] for option in catalog["languages"] if option["id"] in choices]
    components = [option["id"] for option in catalog["components"] if option["id"] in choices]
    added = []
    for option in catalog["components"]:
        if option["id"] in components:
            for dependency in option.get("requires", []):
                if dependency not in languages and dependency not in added:
                    added.append(dependency)
    return languages + added, components, added


def build_plan(catalog, languages, components):
    for key, choices in (("languages", languages), ("components", components)):
        known = {option["id"] for option in catalog[key]}
        if not isinstance(choices, list) or any(not isinstance(choice, str) or choice not in known for choice in choices):
            raise RuntimeError(f"Unexpected {key} selection")

    tags = list(catalog["base_tags"])
    variables = {"workstation_languages": languages}
    for option in catalog["components"]:
        selected = option["id"] in components
        if selected:
            if not set(option.get("requires", [])).issubset(languages):
                raise RuntimeError("Selected tools are missing their required runtimes")
            tags.extend(option["tags"])
        if "setting" in option:
            variables[option["setting"]] = selected
    return variables, list(dict.fromkeys(tags))


def numbered_menu(catalog, options, selected):
    menu = catalog["menu"]
    while True:
        print(f"\n{menu['title']}\n{menu['instructions']}")
        index = 0
        for group, title in GROUPS:
            print(f"\n{title}")
            for option in catalog[group]:
                index += 1
                mark = "x" if option["id"] in selected else " "
                print(f"  {index:2}. [{mark}] {option['label']}")
        answer = input(f"{menu['number_prompt']}: ").strip().lower()
        if not answer:
            return selected
        if answer == "s":
            return None
        if answer == "-":
            selected = set()
            continue
        parts = [part.strip() for part in answer.split(",")]
        if all(part.isascii() and part.isdecimal() and len(part) <= 2 and 1 <= int(part) <= len(options) for part in parts):
            selected = {options[int(part) - 1]["id"] for part in parts}
        else:
            print("Enter valid item numbers from the list.")


def draw_menu(screen, catalog, options, selected):
    import curses

    screen.keypad(True)
    try:
        curses.curs_set(0)
    except curses.error:
        pass
    styles = {"title": curses.A_BOLD, "selected": curses.A_NORMAL, "focus": curses.A_REVERSE}
    if curses.has_colors():
        curses.start_color()
        curses.init_pair(1, curses.COLOR_CYAN, curses.COLOR_BLACK)
        curses.init_pair(2, curses.COLOR_GREEN, curses.COLOR_BLACK)
        curses.init_pair(3, curses.COLOR_BLACK, curses.COLOR_CYAN)
        styles.update(title=curses.color_pair(1) | curses.A_BOLD,
                      selected=curses.color_pair(2), focus=curses.color_pair(3) | curses.A_BOLD)
    menu = catalog["menu"]
    index = 0
    while True:
        height, width = screen.getmaxyx()
        if height < len(options) + MENU_MARGIN or width < MENU_WIDTH:
            return numbered_after_resize
        screen.erase()
        row = 0

        def line(message, style=curses.A_NORMAL):
            nonlocal row
            screen.addnstr(row, 0, message, width - 1, style)
            row += 1

        line(menu["title"], styles["title"])
        line(menu["instructions"])
        offset = 0
        for group, title in GROUPS:
            line(title, styles["title"])
            for option in catalog[group]:
                focused = offset == index
                checked = option["id"] in selected
                style = styles["focus"] if focused else styles["selected"] if checked else curses.A_NORMAL
                line(f"{'>' if focused else ' '} [{'x' if checked else ' '}] {option['label']}", style)
                offset += 1
        line(f"Selected: {len(selected)}")
        line(menu["navigation"], styles["title"])
        line(menu["exit_keys"])
        screen.refresh()
        key = screen.getch()
        if key == curses.KEY_UP:
            index = (index - 1) % len(options)
        elif key == curses.KEY_DOWN:
            index = (index + 1) % len(options)
        elif key == ord(" "):
            selected.symmetric_difference_update({options[index]["id"]})
        elif key in (curses.KEY_ENTER, 10, 13):
            return selected
        elif key == 27:
            return None


numbered_after_resize = object()


def choose(catalog, selected):
    options = [option for group, _ in GROUPS for option in catalog[group]]
    terminal = shutil.get_terminal_size()
    if (sys.stdin.isatty() and sys.stdout.isatty() and os.environ.get("TERM", "dumb") != "dumb"
            and terminal.lines >= len(options) + MENU_MARGIN and terminal.columns >= MENU_WIDTH):
        try:
            import curses
        except ImportError:
            return numbered_menu(catalog, options, selected)
        try:
            result = curses.wrapper(draw_menu, catalog, options, selected)
        except curses.error:
            result = numbered_after_resize
        if result is not numbered_after_resize:
            return result
    return numbered_menu(catalog, options, selected)


def review(catalog, languages, components, added):
    menu = catalog["menu"]
    print(f"\n{menu['review_title']}")
    print("Base Ubuntu tools, shell and security setup: Included")
    for group, title, chosen in (("languages", "Languages", languages), ("components", "Tools", components)):
        options = [option for option in catalog[group] if option["id"] in chosen]
        print(f"\n{title} ({len(options)})")
        if not options:
            print("  None selected")
        for option in options:
            required = " (added as a dependency)" if option["id"] in added else ""
            print(f"  [x] {option['label']}{required}")
            if option.get("detail"):
                print(f"      {option['detail']}")
    print()
    while True:
        answer = input(f"{menu['review_prompt']}: ").strip().lower() or "b"
        if answer in ("a", "b", "s"):
            return answer


def read_git_identity():
    identity = {}
    for key, prompt in (("name", "Git author name"), ("email", "Git author email")):
        result = subprocess.run(["git", "config", "--global", "--get", f"user.{key}"],
                                capture_output=True, text=True, check=False)
        default = result.stdout.strip()
        label = f"{prompt} [{default}]: " if default else f"{prompt}: "
        while True:
            value = input(label).strip() or default
            if value and (key == "name" or ("@" in value and not any(c.isspace() for c in value))):
                identity[f"git_user_{key}"] = value
                break
            print(f"Enter a valid {prompt.lower()}.")
    return identity


def main():
    parser = argparse.ArgumentParser(description="Choose and apply the Workstation setup.")
    parser.add_argument("command", choices=["configure"])
    parser.add_argument("--check", action="store_true", help="Preview the selected Ansible tasks.")
    args = parser.parse_args()
    if os.geteuid() == 0 or not shutil.which("ansible-playbook"):
        parser.error("Run as the Ubuntu development user after installing Ansible.")
    catalog = load_catalog()
    architecture = platform.machine()
    catalog["components"] = [
        option for option in catalog["components"]
        if architecture in option.get("architectures", [architecture])
    ]
    selection = set()
    while True:
        selection = choose(catalog, selection)
        if selection is None:
            return 0
        languages, components, added = split_selection(catalog, selection)
        action = review(catalog, languages, components, added)
        if action == "s":
            return 0
        if action == "a":
            break
    variables, tags = build_plan(catalog, languages, components)
    if variables["workstation_dotfiles_enabled"] and not (HERE / "host_vars/localhost.yml").is_file():
        variables.update(read_git_identity())
    command = ["ansible-playbook", "ansible/site.yml", "--ask-become-pass",
               "--tags", ",".join(tags), "--extra-vars", json.dumps(variables)]
    if args.check:
        command.append("--check")
    return subprocess.run(command, cwd=ROOT, check=False).returncode


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
    except EOFError:
        sys.exit("Input ended before setup was confirmed.")
